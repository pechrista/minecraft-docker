# Home Commands

Adds persistent named homes and a return location to Minecraft Bedrock Dedicated Server.

## Commands

- `/homes:sethome [name]`
- `/homes:home [name]`
- `/homes:delhome [name]`
- `/homes:listhomes`
- `/homes:back`

The pack requires the `@minecraft/server` module. Custom commands are namespaced and do
not require cheats.

Standalone installations default to 10 homes per player. Edit `scripts/config.js` before
starting BDS to change the limit:

```javascript
export const MAX_HOMES = 10;
```

The Docker stack overwrites this value at startup from `MC_HOMES_MAX`.
