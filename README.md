# 🎄 xmass-tree

> A cozy, spinning **ASCII Christmas tree** that lives in your browser ✨
> Made of ~300,000 tiny points and a whole lot of `% * + = @` characters.

👉 **Live demo:** https://cccvvvvv.github.io/xmass-tree/

---

## 🌟 What's inside

| | |
|---|---|
| 🌲 **Growing tree** | The tree grows from the bottom up, each needle flashing white-hot ✨ before cooling to green |
| 🎀 **Decorations** | A drooping gold garland, shiny baubles, 170 twinkling lights and a glowing star on top ⭐ |
| 🎁 **Presents** | Gift boxes with ribbons and bows, sitting on a snowy tree skirt |
| 🛷 **Santa's sleigh** | A sleigh and its reindeer fly across the sky *behind* the tree, leaving a trail of magic dust |
| 🏔️ **Winter scenery** | Snowy mountains, a pine forest and a little village whose windows light up 🏠💡 with smoke curling from the chimneys |
| ❄️ **3 layers of snow** | Far, middle and near flakes for that dreamy depth-of-field feeling |
| 👦👧 **Two little friends** | A boy and a girl watching the tree; she waves 👋 and he hops every few seconds |
| 🎶 **Music box carols** | Jingle Bells, Deck the Halls, We Wish You a Merry Christmas and Silent Night, synthesized live in your browser |
| 📝 **Guestbook** | Visitors can leave a little message 💌, which slowly scrolls by in the corner |
| 💬 **Live chat** | Chat with everyone who's looking at the tree right now, with a live "🎄 N online" counter |

## 🕹️ How to play

- 🖱️ **Drag** (or swipe 📱) to spin the tree yourself
- 🔁 **replay** to watch the tree grow again
- 🎵 Music starts on your first tap (browsers need one click before playing sound 🙈). Press **♪ 음악 끄기** to turn it off
- ⌨️ `Space` pause · `R` replay
- 📝 **방명록 쓰기** to sign the guestbook
- 💬 Chat in the **LIVE CHAT** box (bottom-left, or the 💬 button on phones)

## 🧠 How it works

Everything is a single `index.html`: no build step, no libraries, no image or audio files 🙌

```
3D point cloud  →  rotate (18°/s)  →  perspective projection
      →  z-buffer per character cell  →  Lambert shading
      →  brightness → character  ( . : - = + * % # @ )
      →  colour + bloom glow  →  <canvas>
```

- 🌿 **Branches**: drooping whorls placed with the golden angle, with ambient occlusion so the inner needles sit in shadow
- 🎨 **Glow**: bright cells (lights, star, sparkles) are blurred and added back on top for a soft bloom
- 🔔 **Music**: the Web Audio API plays a music-box tone with a soft bass, pad chords and a little reverb

## 💌 Guestbook & chat setup (Supabase)

The guestbook and the live chat store messages in free [Supabase](https://supabase.com) Postgres tables. The chat uses Supabase Realtime ⚡ to push new messages instantly.

1. 🆕 Create a Supabase project
2. 🧾 Open **SQL Editor** and run, in order, [`guestbook.sql`](./guestbook.sql) → [`chat.sql`](./chat.sql) → [`moderation.sql`](./moderation.sql) → [`scale.sql`](./scale.sql) (tables, read/insert-only policies, per-visitor anti-spam limits, Realtime and a lightweight online counter 📈)
3. 🔑 Put your project URL and **publishable** key in `index.html`:
   ```js
   const SUPABASE_URL = "https://<project-id>.supabase.co";
   const SUPABASE_ANON_KEY = "sb_publishable_...";
   ```
   The publishable key is safe to commit 🔓. Row Level Security only lets visitors **read** and **add** messages, never edit or delete them. ⚠️ Never put a `secret` or `service_role` key here!
4. 🧹 Remove unwanted messages any time from **Table Editor → guestbook / chat**

## 🛡️ Moderation (owner only)

Run [`moderation.sql`](./moderation.sql) once. Every message then carries an anonymous browser ID, and you can ban a troublemaker from the Supabase **SQL Editor** 🔨:

```sql
select ban_chat(123);        -- ban whoever wrote chat message #123
select ban_guestbook(45);    -- ban whoever wrote guestbook entry #45
select unban('abc123xy');    -- lift one ban
select unban_all();          -- lift all bans
```

Banning deletes all of that person's chat and guestbook messages and blocks new ones 🚫. These functions can't be called from the website, only from your Supabase dashboard.

## ⚙️ Little knobs to tweak

| Constant | Default | What it does |
|---|---|---|
| `SPEED` | `18` | Tree rotation, degrees per second 🔄 |
| `GB_REFRESH` | `10` | How often new guestbook messages are fetched (seconds) |
| `GB_SCROLL_SPEED` | `14` | Guestbook auto-scroll speed (px/s) 📜 |
| `GB_COOLDOWN` | `30` | Seconds before the same visitor can post again ⏳ |
| `CHAT_HISTORY` | `50` | Recent chat messages shown when you join 💬 |
| `CHAT_COOLDOWN` | `1.2` | Seconds between chat messages 🐢 |
| `SLEIGH_PERIOD` | `17` | Seconds between sleigh fly-bys 🛷 |

## 🙏 Credits

- 💡 Inspired by an "ASCII Christmas Tree" short video
- 🎼 All carols are traditional, public-domain melodies
- 🤖 Built together with Claude

---

<p align="center">🎅 Merry Christmas & Happy New Year! 🎆</p>
