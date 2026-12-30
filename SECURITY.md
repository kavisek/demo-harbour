# Security Policy

## Report a Vulnerability

Don't open a public issue for a security problem. Instead, report it privately:

1. Go to the **Security** tab of this repository.
1. Click **Report a vulnerability**.
1. Include the affected commit, the steps to reproduce the problem, and the
   impact that you expect.

To report a vulnerability in Harbor, Argo CD, or kind, contact that project.

## Supported Versions

Only the latest commit on `main` receives security fixes.

## Known Limitations

This project is for local use only. It uses public default credentials, plain
HTTP, and anonymous Argo CD admin access. Its ports are bound to `127.0.0.1`.
