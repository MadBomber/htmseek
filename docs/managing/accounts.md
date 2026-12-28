# Accounts

Looking around needs no account. An account is for people who look after HTMseek.

| | Without | With an account |
|---|---|---|
| Overview, Graph, Knowledge, Charts | yes | yes |
| Search | 20 in five minutes | as often as you like |
| Ask | 5 questions an hour | as often as you like |
| Earlier answers | your own and those that were kept | all |
| Keep or remove answers | no | yes |
| Memory, Sources, private collections | no | yes |
| Settings | no | administrators only |
| Making a collection, changing its name or who sees it | no | administrators only |
| Attaching, changing and removing sources; **Ask again** of an enricher | no | administrators only |

An account is an administrator unless it is made with `ADMIN=no`. Only that sets the two apart.

## Signing in

**Sign in** is at the bottom of the rail on the left. **Sign out** is at the top right of the Sources page.

## Making an account

Accounts are made on the computer that runs HTMseek:

```bash
bin/rails htmseek:account EMAIL=you@example.org
```

It asks for a password of at least ten characters.

**An account that may not change the settings** gets `ADMIN=no` after its email. `ADMIN=yes` gives the right back; without `ADMIN` an account keeps what it has. Nothing but `yes` or `no` is taken.

**A forgotten password** is replaced with the same command. The person is then signed out everywhere.

**To remove an account:**

```bash
bin/rails runner 'User.find_by!(email_address: "you@example.org").destroy!'
```
