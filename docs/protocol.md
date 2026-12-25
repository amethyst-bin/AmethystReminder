# Protocol v1

A deployment is a single trusted family/workspace, not a public multi-user service.
HTTPS is required by the client. `GET /health` returns the protocol version.
All other endpoints are JSON POSTs.

- `/v1/enroll`: {secret, name, platform} -> {device, token}. The server assigns a random device ID and bearer token. Only a token hash is persisted.
- `/v1/sync`: bearer auth, {cursor, operations:[{id, record}], ack:[messageId]}. Returns {cursor, records, devices, messages}. Cursor 0 retrieves the complete shared collection. Each record has id, kind, data, deleted, revision, actor and actorName. A shared record must contain data.shared=true. Actor and actorName are stamped by the server, not trusted from the client.
- `/v1/notify`: {id, to, text} queues a message for a single device. The client should keep the same ID when retrying a request with an uncertain result.
- `/v1/inbox`: {ack:[messageId]} retrieves the caller's mailbox without changing sync cursor. Only the recipient can acknowledge messages. Messages are durable until acknowledged.
- `/v1/rename`: {id, name} renames a trusted device; existing history stores the name at the time of the completion.
- `/v1/revoke`: {id, secret} revokes a device, invalidating its bearer token.

Record kinds:
- group: name, icon, color, shared.
- reminder: title, note, groupId, icon, shared, due (RFC3339 UTC), zone (IANA), repeat (once/daily/weekly).
- completion: reminderId, title, occurrence, completedAt, done, shared. ID is reminder ID + colon + UTC occurrence epoch milliseconds.

The server accepts operations in arrival order, retaining the newest record per ID,
and deduplicates operation IDs per device. Deletions are tombstones; retrying the
same operation never resurrects a record. Concurrent edits to the same record are
last server arrival wins. Completion state is separate from the schedule to avoid
an edit overwriting a checkbox. Client persists a durable outbox and replays when
online; an unacknowledged local edit is not overwritten by an incoming snapshot.

The server persists a mutex-protected JSON database with atomic replacement. It is
intended for a small private workspace, not high traffic or horizontal scaling.
Tombstones and operation IDs are retained indefinitely in v1; back up the volume.
