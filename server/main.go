package main

import (
	"crypto/rand"
	"crypto/sha256"
	"crypto/subtle"
	"encoding/hex"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"log"
	"net/http"
	"os"
	"path/filepath"
	"strings"
	"sync"
	"time"
)

type Device struct {
	ID        string `json:"id"`
	Name      string `json:"name"`
	Platform  string `json:"platform"`
	LastSeen  string `json:"lastSeen"`
	Revoked   bool   `json:"revoked"`
	TokenHash string `json:"tokenHash,omitempty"`
}
type Record struct {
	ID        string          `json:"id"`
	Kind      string          `json:"kind"`
	Data      json.RawMessage `json:"data"`
	Deleted   bool            `json:"deleted"`
	Revision  int64           `json:"revision"`
	Actor     string          `json:"actor"`
	ActorName string          `json:"actorName"`
}
type Operation struct {
	ID     string `json:"id"`
	Record Record `json:"record"`
}
type Message struct {
	ID        string `json:"id"`
	From      string `json:"from"`
	FromName  string `json:"fromName"`
	To        string `json:"to"`
	Text      string `json:"text"`
	CreatedAt string `json:"createdAt"`
}
type State struct {
	Devices  map[string]Device  `json:"devices"`
	Records  map[string]Record  `json:"records"`
	Seen     map[string]bool    `json:"seen"`
	Messages map[string]Message `json:"messages"`
	Revision int64              `json:"revision"`
}
type Server struct {
	mu     sync.Mutex
	state  State
	path   string
	secret string
}

func fresh() State {
	return State{Devices: map[string]Device{}, Records: map[string]Record{}, Seen: map[string]bool{}, Messages: map[string]Message{}}
}
func openServer(path, secret string) (*Server, error) {
	s := &Server{path: path, secret: secret, state: fresh()}
	b, err := os.ReadFile(path)
	if err == nil {
		if err = json.Unmarshal(b, &s.state); err != nil {
			return nil, err
		}
	} else if !errors.Is(err, os.ErrNotExist) {
		return nil, err
	}
	if s.state.Devices == nil || s.state.Records == nil || s.state.Seen == nil || s.state.Messages == nil {
		return nil, errors.New("invalid database")
	}
	return s, nil
}
func clone(s State) State {
	b, _ := json.Marshal(s)
	var next State
	_ = json.Unmarshal(b, &next)
	return next
}
func (s *Server) commit(next State) error {
	if err := os.MkdirAll(filepath.Dir(s.path), 0700); err != nil {
		return err
	}
	b, err := json.Marshal(next)
	if err != nil {
		return err
	}
	f, err := os.CreateTemp(filepath.Dir(s.path), ".state-*")
	if err != nil {
		return err
	}
	defer os.Remove(f.Name())
	if _, err = f.Write(b); err != nil {
		f.Close()
		return err
	}
	if err = f.Sync(); err != nil {
		f.Close()
		return err
	}
	if err = f.Close(); err != nil {
		return err
	}
	if err = os.Rename(f.Name(), s.path); err != nil {
		return err
	}
	s.state = next
	return nil
}
func nonce() (string, error) {
	b := make([]byte, 32)
	_, err := rand.Read(b)
	return hex.EncodeToString(b), err
}
func digest(v string) string { h := sha256.Sum256([]byte(v)); return hex.EncodeToString(h[:]) }
func now() string            { return time.Now().UTC().Format(time.RFC3339Nano) }
func reply(w http.ResponseWriter, status int, v any) {
	w.Header().Set("Content-Type", "application/json")
	w.Header().Set("Cache-Control", "no-store")
	w.WriteHeader(status)
	_ = json.NewEncoder(w).Encode(v)
}
func problem(w http.ResponseWriter, status int, msg string) {
	reply(w, status, map[string]string{"error": msg})
}
func decode(w http.ResponseWriter, r *http.Request, v any) bool {
	r.Body = http.MaxBytesReader(w, r.Body, 2<<20)
	d := json.NewDecoder(r.Body)
	d.DisallowUnknownFields()
	if err := d.Decode(v); err != nil {
		problem(w, 400, "Invalid request")
		return false
	}
	if err := d.Decode(new(any)); err != io.EOF {
		problem(w, 400, "Invalid trailing data")
		return false
	}
	return true
}
func validID(s string) bool {
	if len(s) < 1 || len(s) > 200 {
		return false
	}
	for _, r := range s {
		if !(r >= 'a' && r <= 'z' || r >= 'A' && r <= 'Z' || r >= '0' && r <= '9' || strings.ContainsRune("-_:.", r)) {
			return false
		}
	}
	return true
}
func validText(s string, max int) bool { return len(strings.TrimSpace(s)) > 0 && len(s) <= max }
func (s *Server) auth(r *http.Request) (Device, bool) {
	token, ok := strings.CutPrefix(r.Header.Get("Authorization"), "Bearer ")
	if !ok || len(token) != 64 {
		return Device{}, false
	}
	hash := digest(token)
	for _, d := range s.state.Devices {
		if !d.Revoked && subtle.ConstantTimeCompare([]byte(hash), []byte(d.TokenHash)) == 1 {
			return d, true
		}
	}
	return Device{}, false
}
func (s *Server) save(w http.ResponseWriter, next State) bool {
	if err := s.commit(next); err != nil {
		log.Print("database write failed")
		problem(w, 500, "Storage unavailable")
		return false
	}
	return true
}
func (s *Server) enroll(w http.ResponseWriter, r *http.Request) {
	var in struct {
		Secret   string `json:"secret"`
		Name     string `json:"name"`
		Platform string `json:"platform"`
	}
	if !decode(w, r, &in) {
		return
	}
	if subtle.ConstantTimeCompare([]byte(digest(in.Secret)), []byte(digest(s.secret))) != 1 {
		problem(w, 401, "Invalid enrollment secret")
		return
	}
	if !validText(in.Name, 100) || !validText(in.Platform, 30) {
		problem(w, 400, "Invalid device name or platform")
		return
	}
	token, err := nonce()
	if err != nil {
		problem(w, 500, "Random source unavailable")
		return
	}
	id, err := nonce()
	if err != nil {
		problem(w, 500, "Random source unavailable")
		return
	}
	s.mu.Lock()
	defer s.mu.Unlock()
	if len(s.state.Devices) >= 100 {
		problem(w, 409, "Device limit reached")
		return
	}
	next := clone(s.state)
	d := Device{ID: id, Name: strings.TrimSpace(in.Name), Platform: in.Platform, LastSeen: now(), TokenHash: digest(token)}
	next.Devices[id] = d
	if s.save(w, next) {
		d.TokenHash = ""
		reply(w, 201, map[string]any{"device": d, "token": token})
	}
}
func validateRecord(r Record) bool {
	if !validID(r.ID) || len(r.Data) > 32768 {
		return false
	}
	if r.Kind != "group" && r.Kind != "reminder" && r.Kind != "completion" {
		return false
	}
	if r.Deleted {
		return true
	}
	var d map[string]any
	if json.Unmarshal(r.Data, &d) != nil || d == nil {
		return false
	}
	// A sync workspace only accepts explicitly shared records.
	if d["shared"] != true {
		return false
	}
	str := func(k string) string { v, _ := d[k].(string); return v }
	switch r.Kind {
	case "group":
		return validText(str("name"), 200)
	case "reminder":
		due, err := time.Parse(time.RFC3339Nano, str("due"))
		repeat := str("repeat")
		return validText(str("title"), 500) && validID(str("groupId")) && err == nil && !due.IsZero() && (repeat == "once" || repeat == "daily" || repeat == "weekly")
	case "completion":
		_, err := time.Parse(time.RFC3339Nano, str("occurrence"))
		_, ok := d["done"].(bool)
		return validID(str("reminderId")) && err == nil && ok
	}
	return false
}
func publicDevices(st State) []Device {
	out := []Device{}
	for _, d := range st.Devices {
		d.TokenHash = ""
		if !d.Revoked {
			out = append(out, d)
		}
	}
	return out
}
func (s *Server) exchange(w http.ResponseWriter, r *http.Request, d Device) {
	var in struct {
		Cursor     int64       `json:"cursor"`
		Operations []Operation `json:"operations"`
		Ack        []string    `json:"ack"`
	}
	if !decode(w, r, &in) {
		return
	}
	if in.Cursor < 0 || in.Cursor > s.state.Revision || len(in.Operations) > 250 || len(in.Ack) > 250 {
		problem(w, 400, "Invalid cursor or batch")
		return
	}
	for _, op := range in.Operations {
		if !validID(op.ID) || !validateRecord(op.Record) {
			problem(w, 400, "Invalid operation")
			return
		}
	}
	next := clone(s.state)
	for _, op := range in.Operations {
		key := d.ID + ":op:" + op.ID
		if next.Seen[key] {
			continue
		}
		record := op.Record
		if old, ok := next.Records[record.ID]; ok && old.Kind != record.Kind {
			problem(w, 409, "Record kind cannot change")
			return
		}
		next.Revision++
		record.Revision = next.Revision
		record.Actor = d.ID
		record.ActorName = d.Name
		next.Records[record.ID] = record
		next.Seen[key] = true
	}
	for _, id := range in.Ack {
		if m, ok := next.Messages[id]; ok && m.To == d.ID {
			delete(next.Messages, id)
		}
	}
	d.LastSeen = now()
	next.Devices[d.ID] = d
	records := []Record{}
	for _, v := range next.Records {
		if v.Revision > in.Cursor {
			records = append(records, v)
		}
	}
	messages := []Message{}
	for _, m := range next.Messages {
		if m.To == d.ID {
			messages = append(messages, m)
		}
	}
	if s.save(w, next) {
		reply(w, 200, map[string]any{"cursor": next.Revision, "records": records, "devices": publicDevices(next), "messages": messages})
	}
}

// Inbox-only endpoint lets a background worker receive messages without
// touching the reminder database or the foreground synchronization cursor.
func (s *Server) inbox(w http.ResponseWriter, r *http.Request, d Device) {
	var in struct {
		Ack []string `json:"ack"`
	}
	if !decode(w, r, &in) {
		return
	}
	if len(in.Ack) > 250 {
		problem(w, 400, "Too many acknowledgements")
		return
	}
	next := clone(s.state)
	for _, id := range in.Ack {
		if m, ok := next.Messages[id]; ok && m.To == d.ID {
			delete(next.Messages, id)
		}
	}
	messages := []Message{}
	for _, m := range next.Messages {
		if m.To == d.ID {
			messages = append(messages, m)
		}
	}
	if len(in.Ack) > 0 && !s.save(w, next) {
		return
	}
	reply(w, 200, map[string]any{"messages": messages})
}
func (s *Server) notify(w http.ResponseWriter, r *http.Request, d Device) {
	var in struct {
		ID   string `json:"id"`
		To   string `json:"to"`
		Text string `json:"text"`
	}
	if !decode(w, r, &in) {
		return
	}
	if !validID(in.ID) || !validText(in.Text, 1000) {
		problem(w, 400, "Invalid notification")
		return
	}
	target, ok := s.state.Devices[in.To]
	if !ok || target.Revoked {
		problem(w, 404, "Device unavailable")
		return
	}
	key := d.ID + ":message:" + in.ID
	next := clone(s.state)
	if !next.Seen[key] {
		if len(next.Messages) >= 10000 {
			problem(w, 409, "Notification queue full")
			return
		}
		next.Messages[key] = Message{ID: key, From: d.ID, FromName: d.Name, To: in.To, Text: strings.TrimSpace(in.Text), CreatedAt: now()}
		next.Seen[key] = true
	}
	if s.save(w, next) {
		reply(w, 200, map[string]bool{"queued": true})
	}
}
func (s *Server) rename(w http.ResponseWriter, r *http.Request, d Device) {
	var in struct {
		ID   string `json:"id"`
		Name string `json:"name"`
	}
	if !decode(w, r, &in) {
		return
	}
	if !validText(in.Name, 100) {
		problem(w, 400, "Invalid device name")
		return
	}
	// All paired devices belong to one explicitly trusted workspace.
	target, ok := s.state.Devices[in.ID]
	if !ok || target.Revoked {
		problem(w, 404, "Device unavailable")
		return
	}
	next := clone(s.state)
	target.Name = strings.TrimSpace(in.Name)
	next.Devices[target.ID] = target
	if s.save(w, next) {
		reply(w, 200, map[string]any{"devices": publicDevices(next)})
	}
}
func (s *Server) revoke(w http.ResponseWriter, r *http.Request, d Device) {
	var in struct {
		ID     string `json:"id"`
		Secret string `json:"secret"`
	}
	if !decode(w, r, &in) {
		return
	}
	if subtle.ConstantTimeCompare([]byte(digest(in.Secret)), []byte(digest(s.secret))) != 1 {
		problem(w, 403, "Enrollment secret required")
		return
	}
	target, ok := s.state.Devices[in.ID]
	if !ok {
		problem(w, 404, "Device unavailable")
		return
	}
	next := clone(s.state)
	target.Revoked = true
	target.TokenHash = ""
	next.Devices[target.ID] = target
	for k, m := range next.Messages {
		if m.To == target.ID {
			delete(next.Messages, k)
		}
	}
	if s.save(w, next) {
		reply(w, 200, map[string]bool{"revoked": true})
	}
}
func (s *Server) handler() http.Handler {
	mux := http.NewServeMux()
	mux.HandleFunc("GET /health", func(w http.ResponseWriter, r *http.Request) {
		reply(w, 200, map[string]any{"status": "ok", "protocol": 1})
	})
	mux.HandleFunc("POST /v1/enroll", s.enroll)
	for path, h := range map[string]func(http.ResponseWriter, *http.Request, Device){"/v1/sync": s.exchange, "/v1/inbox": s.inbox, "/v1/notify": s.notify, "/v1/rename": s.rename, "/v1/revoke": s.revoke} {
		mux.HandleFunc("POST "+path, func(w http.ResponseWriter, r *http.Request) {
			s.mu.Lock()
			defer s.mu.Unlock()
			d, ok := s.auth(r)
			if !ok {
				problem(w, 401, "Device authentication required")
				return
			}
			h(w, r, d)
		})
	}
	return mux
}
func main() {
	secret := os.Getenv("AMETHYST_ENROLLMENT_SECRET")
	if len(secret) < 32 {
		log.Fatal("Set AMETHYST_ENROLLMENT_SECRET to a random secret of at least 32 characters")
	}
	path := os.Getenv("AMETHYST_DATA")
	if path == "" {
		path = "./data/state.json"
	}
	addr := os.Getenv("AMETHYST_LISTEN")
	if addr == "" {
		addr = "127.0.0.1:8080"
	}
	s, err := openServer(path, secret)
	if err != nil {
		log.Fatal(err)
	}
	srv := &http.Server{Addr: addr, Handler: s.handler(), ReadHeaderTimeout: 5 * time.Second, ReadTimeout: 15 * time.Second, WriteTimeout: 20 * time.Second, IdleTimeout: 60 * time.Second, MaxHeaderBytes: 16384}
	log.Print(fmt.Sprintf("Amethyst Reminder listening on %s", addr))
	log.Fatal(srv.ListenAndServe())
}
