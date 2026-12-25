package main

import (
	"bytes"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"path/filepath"
	"testing"
)

const secret = "test-secret-at-least-thirty-two-characters"

func call(t *testing.T, h http.Handler, path, token string, in any, status int) map[string]any {
	t.Helper()
	b, err := json.Marshal(in)
	if err != nil {
		t.Fatal(err)
	}
	r := httptest.NewRequest(http.MethodPost, path, bytes.NewReader(b))
	if token != "" {
		r.Header.Set("Authorization", "Bearer "+token)
	}
	w := httptest.NewRecorder()
	h.ServeHTTP(w, r)
	if w.Code != status {
		t.Fatalf("%s: status=%d want=%d body=%s", path, w.Code, status, w.Body.String())
	}
	var response map[string]any
	if err = json.Unmarshal(w.Body.Bytes(), &response); err != nil {
		t.Fatal(err)
	}
	return response
}
func enrollTest(t *testing.T, h http.Handler, name string) (string, string) {
	r := call(t, h, "/v1/enroll", "", map[string]string{"secret": secret, "name": name, "platform": "test"}, 201)
	return r["token"].(string), r["device"].(map[string]any)["id"].(string)
}
func syncTest(t *testing.T, h http.Handler, token string, cursor int, ops []Operation) map[string]any {
	return call(t, h, "/v1/sync", token, map[string]any{"cursor": cursor, "operations": ops, "ack": []string{}}, 200)
}
func TestSyncAndMailbox(t *testing.T) {
	path := filepath.Join(t.TempDir(), "state.json")
	s, err := openServer(path, secret)
	if err != nil {
		t.Fatal(err)
	}
	h := s.handler()
	call(t, h, "/v1/enroll", "", map[string]string{"secret": "wrong", "name": "A", "platform": "test"}, 401)
	alice, a := enrollTest(t, h, "Alice")
	bob, b := enrollTest(t, h, "Bob")
	call(t, h, "/v1/sync", "invalid", map[string]any{}, 401)
	op := Operation{ID: "op1", Record: Record{ID: "g1", Kind: "group", Data: json.RawMessage(`{"name":"Shared","shared":true}`)}}
	original := syncTest(t, h, alice, 0, []Operation{op})
	if original["cursor"] != float64(1) {
		t.Fatal(original)
	}
	repeated := syncTest(t, h, alice, 0, []Operation{op})
	if repeated["cursor"] != float64(1) {
		t.Fatal("duplicate incremented revision")
	}
	received := syncTest(t, h, bob, 0, nil)
	row := received["records"].([]any)[0].(map[string]any)
	if row["actor"] != a || row["actorName"] != "Alice" {
		t.Fatal(row)
	}
	// Local records are rejected, not uploaded.
	local := Operation{ID: "op2", Record: Record{ID: "g2", Kind: "group", Data: json.RawMessage(`{"name":"Private","shared":false}`)}}
	call(t, h, "/v1/sync", alice, map[string]any{"cursor": 1, "operations": []Operation{local}}, 400)
	completion := Operation{ID: "op3", Record: Record{ID: "r:123", Kind: "completion", Data: json.RawMessage(`{"shared":true,"reminderId":"r","occurrence":"2026-12-25T10:00:00Z","done":true}`)}}
	syncTest(t, h, bob, 1, []Operation{completion})
	records := syncTest(t, h, alice, 1, nil)["records"].([]any)
	if len(records) != 1 || records[0].(map[string]any)["actorName"] != "Bob" {
		t.Fatal(records)
	}
	msg := map[string]string{"id": "message", "to": b, "text": "Reminder"}
	call(t, h, "/v1/notify", alice, msg, 200)
	call(t, h, "/v1/notify", alice, msg, 200)
	if len(call(t, h, "/v1/inbox", alice, map[string]any{}, 200)["messages"].([]any)) != 0 {
		t.Fatal("message leaked")
	}
	messages := call(t, h, "/v1/inbox", bob, map[string]any{}, 200)["messages"].([]any)
	if len(messages) != 1 {
		t.Fatal(messages)
	}
	id := messages[0].(map[string]any)["id"].(string)
	call(t, h, "/v1/inbox", alice, map[string]any{"ack": []string{id}}, 200)
	if len(call(t, h, "/v1/inbox", bob, map[string]any{}, 200)["messages"].([]any)) != 1 {
		t.Fatal("wrong recipient acknowledged message")
	}
	// Restart and retain credentials and queued message.
	restored, err := openServer(path, secret)
	if err != nil {
		t.Fatal(err)
	}
	h = restored.handler()
	if len(call(t, h, "/v1/inbox", bob, map[string]any{"ack": []string{id}}, 200)["messages"].([]any)) != 0 {
		t.Fatal("message was not acknowledged")
	}
	call(t, h, "/v1/rename", alice, map[string]string{"id": b, "name": "Mom"}, 200)
	del := op
	del.ID = "op4"
	del.Record.Deleted = true
	syncTest(t, h, alice, 2, []Operation{del})
	result := syncTest(t, h, bob, 2, nil)
	if !result["records"].([]any)[0].(map[string]any)["deleted"].(bool) {
		t.Fatal(result)
	}
	call(t, h, "/v1/revoke", alice, map[string]string{"id": b, "secret": "wrong"}, 403)
	call(t, h, "/v1/revoke", alice, map[string]string{"id": b, "secret": secret}, 200)
	call(t, h, "/v1/inbox", bob, map[string]any{}, 401)
}
