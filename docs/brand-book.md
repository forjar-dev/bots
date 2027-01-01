# Forjar Bots — Desktop Brand Book & Component System

Single source of truth for **Forjar Bots** desktop UI (`desktop/theme/tokens.blood`, `desktop/views/components.blood`, `--view storybook`). 100% Forjar Warm Craft branding; zero hardcoded `0x...u32` hex colors inside `desktop/views/*.blood`.

---

## 1. Brand Character
- **Warm Craft, not cold SaaS.** Parchment paper in Light (`#F6F5F1`), warm smoked obsidian in Dark (`#191511`), calm charcoal/espresso elevation steps.
- **Ink for primary actions; Ember only for life & forge energy.** Primary buttons use `p.text` on `p.text_on`; Forjar Ember (`#FF5A1F`) belongs to the Anvil mascot's eyes/sparks and live forging accents.
- **Native desktop, not a web page.** Crisp hairlines, anchored floating popovers, `Esc` closes overlays, zero layout jump when opening menus, zero idle CPU when animations settle.

---

## 2. Color Tokens (`desktop/theme/tokens.blood`)

| Token | Light | Dark | Usage |
|---|---|---|---|
| `window_solid` / `side` | `#F6F5F1` | `#191511` | Window chrome & left sidebar |
| `surface` / `surface_solid` / `canvas_bg` | `#FFFEFA` | `#211D19` | Primary chat & content plane |
| `page` / `card` / `card_raised` | `#FAF9F5` | `#27231F` | Secondary cards & panels |
| `composer_surface` | `#FFFFFF` | `#2E2924` | Elevated composer box |
| `popover` | `#FFFFFF` | `#322C26` | Floating menus, dropdowns, modals |
| `text` | `#1B130E` | `#F6F5F1` | Primary text & primary button fill |
| `text_body` | `#403932` | `#E0DCD5` | Assistant prose |
| `text_2` | `#605951` | `#C6BEB4` | Secondary labels & icons |
| `text_3` | `#706960` | `#AFA69D` | Meta, placeholders, eyebrows |
| `text_4` | `#9B948B` | `#7D756D` | Faint dividers, dot field base |
| `text_on` | `#FFFEFA` | `#191511` | Text on primary `p.text` fills |
| `fill_1` .. `fill_4` | `#F1EFE9` .. `#DCD7CD` | `#2A2520` .. `#453E37` | Hover, pressed & selected states |
| `hairline` / `separator` | `#E6E2DA` | `#3A342E` | Subtle structure lines |
| `separator_strong` | `#D8D3C8` | `#4A433C` | Popover/card borders |
| `ember` / `ember_hover` | `#FF5A1F` / `#E64D14` | `#FF5A1F` / `#E64D14` | Anvil eyes/sparks, live forge accents |
| `waiting` / `waiting_text` | `#AC380B` | `#FF8656` | Needs-you states & badges |
| `failed` / `failed_text` | `#CD2B31` | `#E5484D` / `#FF9592` | Destructive actions & errors |
| `success` / `success_text` | `#2B9A66` / `#136B44` | `#30A46C` / `#3DD68C` | Available, connected, done |
| `working` | `#CC4E00` | `#F76B15` | Active tool / worker execution |
| `merged` / `merged_text` | `#8250DF` | `#A371F7` / `#C4A7FF` | Merged PR pills |
| `unread_blue` | `#3B82F6` | `#3B82F6` | Unread dot indicator |

### Anvil Mascot Palette (5 Body Colors, Color-Only Picker)
- `ink`: `#1B130E` (Light) / `#F6F5F1` (Dark)
- `clay`: `#874933` (Light) / `#ECAD94` (Dark)
- `moss`: `#426150` (Light) / `#A7C7AE` (Dark)
- `sky`: `#305B75` (Light) / `#96BED8` (Dark)
- `violet`: `#675178` (Light) / `#C7AFD8` (Dark)
- Eyes & sparks: always `#FF5A1F`.

Poses are **automatic from live state** (never user-selectable): `idle`, `asking`, `working`.
`thinking` and `done` are animation states only; with reduced motion or a paused bot the anvil is
static.
- `idle`: quiet vertical eyes, occasional blink (`6.4 s` interval)
- `working`: hammer dip (`+0.7` vb, `0.9 s`) + 3 staggered diamond sparks
- `asking` (`Needs you`): taller eyes + bobbing spark (`1.6 s`)
- `thinking`: side eye glance (`3.2 s`) + pulsing side spark
- `done`: celebratory hop (`-1.8` vb) + happy `^ ^` eyes

---

## 3. Typography (sizes used by the views)
- **Home hero**: `26 pt`, Semibold
- **Page / Board / dialog title**: `16 pt`, Semibold
- **Section title**: `13 pt` (`14 pt` in Storybook), Semibold
- **Chat capsule title**: `13.5 pt`
- **Chat prose**: `14 pt`, line-height `1.52`
- **Menu row**: `12.5 pt`, Medium, line-height `1.2`
- **Row detail / meta**: `12 pt`, `p.text_3`
- **Eyebrow / badge**: `11 pt`, Semibold, `p.text_3`
- **Monospace**: `11–12.5 pt`, `FACE_MONO`, branches, paths, code and shortcuts

---

## 4. Spacing, Heights & Radii
- **Heights**: tag/pill `20–24 pt`; icon buttons `24–36 pt` (usually `28`); standard button `32 pt`;
  large button `36 pt`; menu row `30 pt`.
- **Radii**: `kbd` `5`; icon button `7–8`; menu row `8`; input `7`; card and popover `12`; dialog
  `16` (reopen and rename `12`, Changes `14`); pills and the chat composer use capsule or `20`.

---

## 5. Popover, Menu & Dark-Mode Rules (MANDATORY)
1. **Never render menus inline.** Every menu (`bot_menu`, `chat_menu`, `ticket_options`, `model_menu`, `add_project_menu`, `machine_dropdown`, `attach_menu`, `terminal_picker`) renders as an `overlay: true` card on `root_stack`.
2. **Consistent dismissal**: clicking outside closes; pressing `Esc` closes; pressing the trigger a second time closes; clicking a menu row acts and closes.
3. **Zero Blood Dark `.Button` cutouts**: NEVER pass `bg: .None` to `v.button_styled`. Every transparent button or menu row uses `bg: .Some(desktop.theme.color_of(p.transparent))` or `draw_menu_row` (`v.row` + `v.on_click`). Enforced automatically by `./scripts/check`.

---

## 6. Home Motion Contract
- Background uses an interactive topographic dot field (`desktop/views/home_field.blood`) drawn via `v.paint_rect` + `v.paint_text` (no `v.canvas` caps).
- Cursor lens (`r = 210 pt`) smoothly reveals ASCII contour glyphs (`· : - = + * #`) tinted toward `p.ember` / `p.text_2`.
- Content clearance mask keeps the centered hero + composer card completely calm and legible.
- Sleeps at **0 FPS** the moment the lens settles or when `MotionPref != .Full`.

---

## 7. App Icon (macOS 26 Tahoe)
- Compiled via `xcrun actool` into `Contents/Resources/Assets.car` (`AppIcon.appiconset`, `CFBundleIconName = AppIcon`) with `AppIcon.icns` fallback:
  - **Light**: warm cream squircle `#F6F5F1` + dark ink anvil `#1B130E` + `#FF5A1F` eyes.
  - **Dark**: warm obsidian squircle `#1C1A18` + ivory anvil `#F6F5F1` + `#FF5A1F` eyes.

---

## 8. Component Storybook
`./out/forjar-bots --demo --no-daemon --theme light --view storybook` (or `--theme dark`, or `⌘K` →
**Open Component Storybook**) shows color swatches, the static anvil poses in every color, buttons,
menu rows, pills, badges, cards, provider icons, worker profile rows, StageRail, template cards,
KnowledgeDiffCard and the wake-run timeline.
