# Lyricist site activity

The one dashboard lives at the root of the stats Worker. The Mac app, Sparkle updates, README and direct GitHub downloads are outside this count.

## Local preview

From the Lyricist repo, run these in separate shells.

```sh
python3 -m http.server 18438 --bind 127.0.0.1 --directory docs
```

```sh
cd analytics
npx --yes wrangler@4.177.0 dev --local --port 18437 --var PASSWORD:preview
```

Visit http://127.0.0.1:18438/ and open http://127.0.0.1:18437/ as lyricist with password preview. Keep this password local. Reload the site and click Download twice in one browser. A second browser profile that only visits should produce 2 visitors, 1 who clicked, 2 total clicks and 50% conversion in a clean store. Close the tabs and active visitors should reach zero within 70 seconds.

## Going live

After approval, deploy the Worker from this directory, set the PASSWORD secret to a long randomly generated ASCII password, and verify that / and /stats?range=7 return 401 without credentials. Set data-endpoint in docs/index.html to the deployed HTTPS URL ending in /event before publishing the page. An empty endpoint disables collection outside the preview. Restrict event volume at the edge before launch. The origin filter blocks unrelated browser origins but cannot authenticate public traffic.

## What gets counted

The site stores a random browser ID in local storage. It skips tracking when Global Privacy Control or Do Not Track is on. Clearing storage or using another browser creates a new visitor. The Worker keeps one record per browser per UTC hour, with last activity time, click count, first referring hostname in that hour, country and device category. No automatic expiry is configured. The table keeps no raw IPs, full URLs or user agents. A browser can appear under several sources over time.

Visible pages check in every 25 seconds. Active means seen in the last minute. The dashboard refreshes every 10 seconds. Daily periods start at midnight UTC. Visitors and clickers are distinct across the whole selected period, so the bars need not sum to the totals.
