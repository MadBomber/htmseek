# Accounts

There are three sorts of people for HTMseek: a visitor, who is not signed in; somebody with an account; and an administrator.

| | Visitor | Account | Administrator |
|---|---|---|---|
| Public collections: Start, Search, Distributions, Graph | yes | yes | yes |
| Ask | 5 questions an hour | yes | yes |
| Preferences | yes | yes | yes |
| Private collections | no | yes | yes |
| Memory, Sources, Jobs, Plugins | no | yes | yes |
| **Read now**, **Pause** and **Go on** of a source | no | yes | yes |
| Forget a document | no | yes | yes |
| Make a collection, change its name or who sees it | no | no | yes |
| Attach, change and remove a source | no | no | yes |
| Settings | no | no | yes |
| Hold the work of the models | no | no | yes |

An account is an administrator unless it is made with `ADMIN=no`.

If HTMseek runs on your own computer and only you use it, you need one account, your own, and the rest of this page matters little.

## Signing in and out

**Sign in** is in the rail. A page that needs an account leads to the form by itself.

**Sign out** is at the right of the bar at the top, beside your address, on these pages: Collections, Sources, Settings, Plugins, Jobs and Preferences. The pages inside a collection (Start, Search, Ask and Memory) show neither your address nor **Sign out**. From there, open **Collections** in the rail first.

## Making an account

Accounts are made in the Terminal, in the folder of HTMseek:

```bash
bin/rails htmseek:account EMAIL=you@example.org
```

It asks for a password of ten characters or more. The password does not show while you type. Then it says: *you@example.org can sign in, as an administrator.*

**An account that is no administrator** gets `ADMIN=no`:

```bash
bin/rails htmseek:account EMAIL=reader@example.org ADMIN=no
```

`ADMIN=yes` gives the right back. Without `ADMIN`, an account that exists keeps what it has.

**A forgotten password** is replaced with the same command. The person is then signed out everywhere.

**To remove an account:**

```bash
bin/rails runner 'User.find_by!(email_address: "reader@example.org").destroy!'
```

It says nothing when it worked.
