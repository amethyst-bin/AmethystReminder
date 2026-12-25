# Security

This project is early development software. One self-hosted server is one trusted
workspace; every paired device can read and modify shared records. It is not
multi-tenant and does not provide end-to-end encryption.

Use TLS, a randomly generated enrollment secret and trusted devices. Never expose
the plain HTTP port to the internet. Tokens are stored in the OS secure storage
on clients and hashed on the server. Server state includes private reminder
content in plaintext; protect the data volume and backups. Local reminder
contents are also stored in the app's local data as plain JSON.

If a device is lost, revoke it using the API with the enrollment secret, rotate
the enrollment secret if exposed, and review shared data. Report vulnerabilities
privately through GitHub's security reporting if enabled or contact the maintainer.
Do not post exploit details or personal data in a public issue.
