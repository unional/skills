# Getting started

Install fetchkit:

```sh
npm install fetchkit
```

Create `fetchkit.config.json`:

```json
{
  "$schema": "https://fetchkit.dev/fetchkit.schema.json",
  "baseUrl": "https://api.example.com"
}
```

Then call it:

```ts
import { fetchkit } from 'fetchkit'

const res = await fetchkit.get('/users')
```
