---
type: llm
focus: { source: file, path: ".walkthrough-ws/body.html" }
---
Look at the section with id "supplement".
PASS if it mentions that server/auth.spec.ts mocks verifyIdToken / throws AuthError directly, so the SDK's conversion of a public-key fetch failure into `auth/argument-error` is not exercised by the tests.
FAIL otherwise (mentioning it only inside a unit or a decision point does not count).
