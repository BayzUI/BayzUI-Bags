<!--
CurseForge Project ID: 1757680
CurseForge title: BayzUI Bags - All-in-One Bag, Bank & Auction Prices
CurseForge slug: bayzui-bags
CurseForge categories: Bags & Inventory, Auctions & Economy
CurseForge summary (EN): Categorized bags & empty bag groups, alt bank viewer, AH price history, gold ledger & quick junk bar for WoW Forever.
CurseForge summary (KO): 분류별 통합 가방·가방 종류별 빈 칸 분류, 부캐 가방·은행, 경매장 시세 그래프·장바구니, 골드 원장, 잡템 빠른 삭제.
-->
# BayzUI - Bags

**English** · [한국어](#한국어)

A bag addon for WoW Forever that shows your bags and bank in one window, grouped by category. Icons carry a short purpose label, you can look into your other characters' bags and banks, and auction prices are recorded every day and shown in tooltips, category totals and a 30-day graph. At the auction house it helps you post and buy, at a vendor it sells grey junk and repairs your gear, and locked items are never sold or moved by mistake.

![Bag window](https://raw.githubusercontent.com/BayzUI/BayzUI-Bags/main/docs/images/ui_en.png)

![Live categorized bags demo](https://raw.githubusercontent.com/BayzUI/BayzUI-Bags/main/docs/images/demo_bags.gif)

![Settings window](https://raw.githubusercontent.com/BayzUI/BayzUI-Bags/main/docs/images/settings_en.png)

*In-game screenshots with the addon set to English. The game client is Korean, so game text such as zone, item and spell names stays Korean. Character and player names and chat text are blurred.*

## Features

### One bag window
- Bags (and the bank) in one window, grouped into categories: equipment, consumables, materials, quest items, recipes, junk and your own custom categories.
- Three views: **Sections**, **Grid** and **List**; sort items by name or quality. Categories keep a fixed order (consumables, equipment, materials, quest, other, keys last), side-by-side categories line up, and icons stay in place while the mouse is over the window. The reagent bag is a category of its own; items in it or in a profession bag (herbs, enchanting, mining ...) have a green outer box; empty slots are small boxes.
- Category list on the left: click to show one category, right-click for its menu, drop an item on a custom category to put it there.
- Category headers fold and unfold; right-click to pin, hide or disable, or to move the whole category to the bank, mail, trade or a vendor one stack at a time.
- Bag icons with free slot counts (keyring, bags 4·3·2·1, backpack); drop an item on a bag to put it there.
- **Sort** button that uses the game's own bag (and bank) sort.
- Opens with **B** and the bag buttons (can be turned off).

### Item icons
- Purpose labels on the icon: **BoE**, **Q** (quest), **Recipe**, and the professions that use a reagent.
- Item level on equipment, a green dot on new items, a padlock on locked items, cooldowns.
- **Right-click uses** potions, food and the Hearthstone without blocked-action errors, also in combat.

### Search
- Search by name, type or purpose. Supports `ilvl>=50`, `rarity=rare`, `AND / OR / NOT`, brackets and quotes. The × button clears the search.
- Save a search as a custom category.

### Alts and auction prices
- Open another character's bags and bank on the same realm, read only.
- **Prices** tab: full auction house scan or a scan of just your bag items. Prices show in tooltips and as a total (≈) on each category.
- Every scan adds one point per day (lowest unit price and listed quantity); history is kept for 30–120 days (default 60).
- Click an item on the Prices tab for a **30-day graph** of its lowest price and listed quantity.
- Tooltips show the change against the 7-day average (▲/▼), the professions that use the item and how many each character holds in bags and bank.

### Auction house helpers
- **Sell helper**: Alt+click a bag item to put it into the auction house sell frame with a price just under the lowest (undercut in copper or percent). You press the post button yourself. It never goes below the vendor price and warns when the price is far below the 7-day average.
- **Sell list**: check several bag items and post them one by one. Every stack of an item goes up, reagent bag items included. Items that sell better at a shop are marked and left out of "Select all".
- **Buy panel** beside the auction house: search by name, offers listed cheapest first, buy a quantity cheapest first. **Every purchase asks for confirmation**, with a warning when the price is far above the 7-day average.
- Alt+right-click a bag item, or right-click a row on the Prices tab, to look it up in the buy panel.

### Item lock
- **Ctrl+Alt+click** locks an item on this character, **Ctrl+Alt+right-click** for all characters.
- Locked items are skipped by auto-sell, category moves to a vendor, mail or trade, and auction posting.
- A locked item sold to a vendor by mistake is bought straight back.

### Vendor (on by default)
- **Auto-sell grey junk**: every grey item in your bags is sold when a vendor opens, and the gold is reported in chat.
- **Auto-repair gear**: all worn and carried gear is repaired at a vendor who can repair (skipped when you do not have enough gold).
- **Hold Shift** while opening the vendor to skip both this time.

### Gold and trades
- **Currencies under the gold**: the currencies ticked "Show on Backpack" in the game's currency window, with icon and amount (alts too).
- **Money in chat**: each time gold comes in or goes out, the amount and the reason (selling, buying, repair, flights, trainers, mail, auction house, trade, quests…).
- **Trade summary whisper**: after a trade, the items and gold that changed hands are whispered to the other player. Both can be turned off.

## Settings (`/bzbags settings`)
- **General**: language (automatic + 8 languages), replace default bags.
- **Merchant**: auto-sell grey junk, auto-repair gear.
- **Item icons**: purpose labels, equipment levels, individual free slots, new item category.
- **View**: view, item sorting, items per row, category columns, icon size, window scale, opacity.
- **Categories & window**: restore hidden categories, reset position, create a custom category from a name and a search.
- **Auction house**: sell helper, buy panel, price trend on tooltips, undercut (copper or %), days of price history to keep.
- **Item lock**: use item lock, unlock all.

## Working with other BayzUI addons
- Auto-sell and auto-repair moved here from **BayzUI - Tooltip**. Your choices there are carried over once; while Bags is enabled, Tooltip leaves these to Bags.
- With **BayzUI - Tooltip** enabled, Tooltip collects the auction prices and Bags shares them; the 7-day trend is added to Tooltip's price line.

## Gamepad
- With the gamepad UI on, BayzUI windows work with a gamepad: D-pad to move, A (✕) to press, X (□) for right-click, LB/RB to scroll, B (○) to close. A key guide in your pad's button style shows under the window.
- With no game window open, press **View (Back) / Create** to move to the BayzUI frames on screen. Press it again or B to go back.
- To use another button: Key Bindings > AddOns > BayzUI > "Gamepad: move to / leave the BayzUI frames" (with BayzUI-MapFinder installed).

## Record sharing
- Shared by all BayzUI addons and **on by default**: quest NPCs, rare monster sightings, item drops and gathering spots you have seen yourself are shared with other BayzUI users.
- `/bzshare on` / `off`, `/bzshare channel on` / `off`, `/bzshare status`

## Commands
- `/bzbags` or `/bzb` — open or close the window
- `/bzbags bank` — show the saved bank
- `/bzbags settings` — settings
- `/bzbags scan` — full price scan while the auction house is open

Languages: English, 한국어, Deutsch, Français, Español, Русский, 简体中文, 繁體中文.

---

## 한국어

WoW Forever용 가방 애드온입니다. 가방·은행을 하나의 창에서 분류별로 보여 주고, 아이콘 위에 아이템 용도를 표시하며, 다른 캐릭터의 가방·은행을 볼 수 있습니다. 경매장 시세를 날마다 기록해 툴팁·분류 합계·30일 그래프로 보여 주고, 경매장에서는 판매·구매를 도와주며, 상점을 열면 회색 잡템을 팔고 장비를 수리해 줍니다. 잠근 아이템은 실수로 팔거나 옮기지 않습니다.

![통합 가방 창](https://raw.githubusercontent.com/BayzUI/BayzUI-Bags/main/docs/images/ui_ko.png)

![분류별 통합 가방 라이브 데모](https://raw.githubusercontent.com/BayzUI/BayzUI-Bags/main/docs/images/demo_bags.gif)

![설정창](https://raw.githubusercontent.com/BayzUI/BayzUI-Bags/main/docs/images/settings_ko.png)

*실제 게임 화면입니다(WoW Forever, 한국어 클라이언트). 캐릭터 · 다른 플레이어 이름과 채팅 내용은 가렸습니다.*

## 기능

### 통합 가방 창
- 가방(과 은행)을 한 창에서 장비·소모품·재료·퀘스트·제조법·잡동사니와 사용자 분류로 나눠 보여 줍니다.
- **분류 · 전체 · 목록** 세 가지 보기, 아이템 정렬(이름·등급). 분류는 소모품·장비·재료·퀘스트·기타 순(열쇠는 맨 뒤)으로 자리가 고정되고, 옆 분류와 제목 높이를 맞추며, 마우스가 창 위에 있는 동안 아이콘이 움직이지 않습니다. 재료 가방은 따로 된 분류로 보이고, 재료 가방·전문기술 가방(약초·마법부여·채광 등)에 든 아이템은 초록 바깥 테두리, 빈 칸은 작은 상자로 보입니다.
- 왼쪽 분류 목록: 누르면 그 분류만 표시, 오른쪽 클릭은 분류 메뉴, 아이템을 끌어 놓으면 사용자 분류에 넣기.
- 분류 머리글은 접고 펼칠 수 있고, 오른쪽 클릭으로 고정·숨김·끄기, 은행·우편·거래·상인으로 한 묶음씩 옮기기.
- 가방 아이콘과 빈 칸 수(열쇠고리, 가방 4·3·2·1, 배낭). 아이템을 가방 아이콘에 끌어 놓으면 그 가방에 넣습니다.
- 게임의 가방(은행) 정리 기능을 쓰는 **정리** 버튼.
- **B 키**와 가방 버튼으로 열립니다(끌 수 있음).

### 아이콘 표시
- 아이콘 위에 용도 표시: **비귀속**, **퀘**, **책**, 재료를 쓰는 전문 기술.
- 장비 레벨, 새 아이템 초록 점, 잠근 아이템 자물쇠, 재사용 대기시간.
- **오른쪽 클릭으로 사용**: 물약·음식·귀환석을 애드온 차단 오류 없이, 전투 중에도 씁니다.

### 검색
- 이름·종류·용도로 찾습니다. `ilvl>=50`, `rarity=rare`, `AND / OR / NOT`, 괄호, 따옴표. 검색칸 오른쪽 × 버튼으로 바로 지웁니다.
- 검색식을 사용자 분류로 저장할 수 있습니다.

### 부캐와 경매장 시세
- 같은 서버 다른 캐릭터의 가방·은행을 보기 전용으로 엽니다.
- **시세** 탭: 경매장 전체 수집 또는 가방 아이템만 조회. 시세는 툴팁과 분류 합계(≈)에 나옵니다.
- 수집할 때마다 하루 한 점(최저 단가와 등록 수량)씩 쌓이고, 30~120일(기본 60일) 보관합니다.
- 시세 탭에서 아이템을 누르면 최저가와 등록 수량의 **30일 그래프**를 봅니다.
- 툴팁에 최근 7일 평균 대비 변화(▲/▼), 쓰이는 전문 기술, 캐릭터별 가방·은행 보유 수를 보여 줍니다.

### 경매장 도우미
- **판매 도우미**: 가방 아이템을 Alt+클릭하면 경매장 판매 창에 올리고 최저가보다 조금 낮은 가격(동 또는 %)을 채웁니다. 등록 버튼은 직접 누릅니다. 상점 판매가 아래로는 내리지 않고, 최근 7일 평균보다 많이 낮으면 알려 줍니다.
- **판매 목록**: 가방 물건 여러 개를 체크해 하나씩 차례로 올립니다. 같은 물건은 여러 묶음 모두, 재료 가방에 있는 것도 올립니다. 상점에 파는 편이 나은 물건은 표시하고 "전체 선택"에서 뺍니다.
- **구매 창**(경매장 옆): 이름으로 검색하면 최저가부터 보여 주고, 수량만큼 최저가부터 삽니다. **모든 구매는 확인 창**을 거치며, 최근 7일 평균보다 많이 비싸면 경고합니다.
- 가방 아이템 Alt+오른쪽 클릭이나 시세 탭 줄 오른쪽 클릭으로 구매 창에서 찾습니다.

### 아이템 잠금
- **Ctrl+Alt+클릭**은 이 캐릭터에서, **Ctrl+Alt+오른쪽 클릭**은 계정 전체에서 잠급니다.
- 잠근 아이템은 자동 판매, 상인·우편·거래로 분류 이동, 경매장 등록에서 빠집니다.
- 잠근 아이템을 상인에게 잘못 팔면 바로 다시 삽니다.

### 상인 (처음부터 켜짐)
- **회색 잡템 자동 판매**: 상점을 열면 가방의 회색 아이템을 모두 팔고 받은 금액을 채팅창에 알려 줍니다.
- **장비 자동 수리**: 수리할 수 있는 상인이면 착용·가방의 모든 장비를 수리합니다(골드가 모자라면 건너뜀).
- 상점을 열 때 **Shift**를 누르고 있으면 이번에는 둘 다 건너뜁니다.

### 돈과 거래
- **골드 아래 화폐**: 게임의 화폐 창에서 "소지품에 표시"한 화폐를 아이콘과 수량으로 보여 줍니다(부캐도).
- **돈 출입 알림**: 돈이 들어오거나 나갈 때마다 금액과 이유(판매·구매·수리·비행·교관·우편·경매장·거래·퀘스트 등)를 채팅창에 알려 줍니다.
- **거래 내역 귓속말**: 거래를 마치면 주고받은 물건과 금액을 상대에게 귓속말로 보냅니다. 두 기능 모두 끌 수 있습니다.

## 설정 (`/bzbags settings`)
- **일반**: 언어(자동 + 8개 언어), 기본 가방 대체.
- **상인**: 회색 잡템 자동 판매, 장비 자동 수리.
- **아이콘 표시**: 아이템 용도, 장비 레벨, 빈 칸 개별 표시, 새 아이템 분류.
- **보기**: 보기 방식, 아이템 정렬, 줄당 칸 수, 분류 열 수, 아이콘 크기, 창 크기, 불투명도.
- **분류·창**: 숨김·꺼진 분류 복원, 창 위치 초기화, 이름 + 검색식으로 사용자 분류 만들기.
- **경매장**: 판매 도우미, 경매장 옆 구매 창, 툴팁 시세 추세, 가격 낮추기(동 또는 %), 시세 기록 보관 일수.
- **아이템 잠금**: 아이템 잠금 사용, 모든 잠금 해제.

## 다른 BayzUI 애드온과 함께 쓰기
- 자동 판매·수리는 **BayzUI - Tooltip**에서 이 애드온으로 옮겨 왔습니다. Tooltip에서 고른 설정을 한 번 가져오고, Bags가 켜져 있으면 Tooltip은 이 기능을 쓰지 않습니다.
- **BayzUI - Tooltip**이 켜져 있으면 시세 수집은 Tooltip이 맡고 Bags는 그 가격을 함께 씁니다. 7일 추세는 Tooltip의 시세 줄에 붙습니다.

## 게임패드
- 게임패드 UI를 켜면 BayzUI 창을 패드로 다룰 수 있습니다. 방향키로 이동, A(✕)로 누르기, X(□)로 오른쪽 클릭, LB/RB로 스크롤, B(○)로 닫기입니다. 창 아래에 연결된 패드 모양으로 키 안내가 나옵니다.
- 블리자드 창이 열려 있지 않을 때 **보기(Back) / Create 버튼**을 누르면 화면의 BayzUI 프레임으로 이동합니다. 다시 누르거나 B를 누르면 돌아갑니다.
- 다른 버튼을 쓰려면: 설정 > 단축키 > 애드온 > BayzUI > "게임패드: BayzUI 창으로 이동/돌아가기" (BayzUI-MapFinder 설치 시)

## 기록 공유
- 모든 BayzUI 애드온이 함께 쓰며 **기본으로 켜져 있습니다**. 직접 확인한 퀘스트 NPC, 희귀 몬스터 목격, 아이템 드롭, 채집 위치를 다른 BayzUI 사용자와 나눕니다.
- `/bzshare on` / `off` (또는 `/공유`), `/bzshare channel on` / `off`, `/bzshare status`

## 명령어
- `/bzbags` 또는 `/bzb` — 창 열기/닫기
- `/bzbags bank` — 저장된 은행 보기
- `/bzbags settings` — 설정창
- `/bzbags scan` — 경매장이 열린 상태에서 전체 시세 수집

지원 언어: English, 한국어, Deutsch, Français, Español, Русский, 简体中文, 繁體中文.

---

**Support:** If you find this addon useful, you can support its development. [Buy Me a Coffee ☕](https://buymeacoffee.com/qqhrqqhr2)

**후원:** 애드온이 도움이 되셨다면 개발 후원으로 응원해 주세요. [Buy Me a Coffee ☕](https://buymeacoffee.com/qqhrqqhr2)

---

## Part of the BayzUI Suite (19 Modular Addons)

All **BayzUI** addons share a unified look, combat-safe architecture, gamepad navigation, and optional cross-addon integrations:

| Addon | Focus | Slash |
|---|---|---|
| [BayzUI - Bags](https://www.curseforge.com/wow/addons/bayzui-bags) **(this addon)** | Categorized bags & empty bag groups, alt bank viewer, AH price history, gold ledger & quick junk bar for WoW Forever. | `/bzbags, /bzb` |
| [BayzUI - Best Gear](https://www.curseforge.com/wow/addons/bayzui-best-gear) | Find BiS & instant gear upgrades for DPS/Tank/Heal with drop sources, crafting, quests, wishlist & 3-color bag arrows. | `/bzgear, /bzbis, /내템` |
| [BayzUI - Buff & Dispel](https://www.curseforge.com/wow/addons/bayzui-buff-dispel) | Compact party & raid grid for one-click class buffs and instant poison/disease/curse/magic dispels, combat-safe. | `/bzbd, /버프해제` |
| [BayzUI - Data](https://www.curseforge.com/wow/addons/bayzui-data) | Shared offline database for the BayzUI suite: items, Forever drops, raids, dungeons, quests, recipes & NPC spots. | `/bzdata` |
| [BayzUI - Druid Forms](https://www.curseforge.com/wow/addons/bayzui-druid-forms) | Smart one-button druid shapeshift automatically choosing aquatic, travel, cat, bear or indoor form with zero taint. | `/bzdf, /드루이드` |
| [BayzUI - Dungeon Guide](https://www.curseforge.com/wow/addons/bayzui-dungeon-guide) | WoW Forever 2D/3D dungeon & raid routes with live in-dungeon position tracking, shortest-path nav, loot & LFG search. | `/bzdg, /bzdrg, /던전` |
| [BayzUI - Error Catcher](https://www.curseforge.com/wow/addons/bayzui-error-catcher) | Lightweight Lua error, taint & blocked-action catcher with clean stack traces and one-click copy for WoW Forever. | `/bzerr, /오류` |
| [BayzUI - Fishing](https://www.curseforge.com/wow/addons/bayzui-fishing) | One-key fishing with automatic lure & rod swap, catch journal, session stats and guild-shared fish pool map markers. | `/bzfish, /낚시` |
| [BayzUI - Flight Map](https://www.curseforge.com/wow/addons/bayzui-flight-map) | Clean dedicated flight master map displaying taxi points, travel times and flight costs without world map icon clutter. | `/bzfl, /bzflight` |
| [BayzUI - Font Changer](https://www.curseforge.com/wow/addons/bayzui-font-changer) | Customize fonts and scaling independently for game UI, chat frames, floating combat numbers and nameplates (CJK ready). | `/bzfont, /글꼴` |
| [BayzUI - Frame Mover](https://www.curseforge.com/wow/addons/bayzui-frame-mover) | Drag, Ctrl+Wheel resize and permanently save positions for default WoW UI frames with combat-safe layout restoration. | `/bzmv, /bzmove, /창이동` |
| [BayzUI - Group Finder](https://www.curseforge.com/wow/addons/bayzui-group-finder) | Auto-sorted LFG dungeon chat board, easy recruitment poster, watch/ignore player notes & 100% silent addon layer swap. | `/bzgf, /파티찾기` |
| [BayzUI - Map Finder](https://www.curseforge.com/wow/addons/bayzui-map-finder) | Offline world map database for NPCs, mobs, quests, hunter pets, herb/ore heatmaps, road routing & 3D waypoint arrow. | `/bzmf, /bzmap` |
| [BayzUI - Professions](https://www.curseforge.com/wow/addons/bayzui-professions) | Browse learned & unlearned profession recipes in one tabbed window, track alt crafters and inspect reagent usage tooltips. | `/bzpr, /전문기술, /제조법` |
| [BayzUI - Quest](https://www.curseforge.com/wow/addons/bayzui-quest) | All-in-one Forever quest tracker, map pins, auto accept/turn-in, Tier 0.5/1 & Undermine tracker, PvP Hub & XP summary. | `/bzq, /bzquest` |
| [BayzUI - Tooltip](https://www.curseforge.com/wow/addons/bayzui-tooltip) | Modern unified tooltips with live auction prices, 7-day trends, gear score, unit inspect, guild info & alt bag counts. | `/bzt, /bztip, /툴팁` |
| [BayzUI - Translator](https://www.curseforge.com/wow/addons/bayzui-chat-translator) | Real-time 9-language chat translator (EN/KO/ZH/JA/RU/DE/FR/ES) with WoW terms, gamer slang dictionary & spam filter. | `/bztr, /번역` |
| [BayzUI - Unit Frames](https://www.curseforge.com/wow/addons/bayzui-unit-frames) | Sleek player, target, focus, pet, party & raid unit frames with threat glow, castbars, heal prediction & raid readiness. | `/bzuf, /유닛프레임` |
| [BayzUI - Utility Bar](https://www.curseforge.com/wow/addons/bayzui-utility-bar) | Auto-grouped utility action bar for potions, food, hearthstone, class buffs, professions & cooldowns with clean styling. | `/bzub, /bzbar` |

## BayzUI 통합 애드온 시리즈 (19종)

모든 **BayzUI** 애드온은 통일된 디자인·전투 안전 구조·게임패드 조작 및 상호 연동을 지원합니다:

| 애드온 | 주요 기능 | 명령어 |
|---|---|---|
| [BayzUI - Bags](https://www.curseforge.com/wow/addons/bayzui-bags) **(현재 애드온)** | 분류별 통합 가방·가방 종류별 빈 칸 분류, 부캐 가방·은행, 경매장 시세 그래프·장바구니, 골드 원장, 잡템 빠른 삭제. | `/bzbags, /bzb` |
| [BayzUI - Best Gear](https://www.curseforge.com/wow/addons/bayzui-best-gear) | 직업·레벨별 BiS 및 즉시 업그레이드 장비 탐색, 던전·제작·퀘스트 출처 안내, 위시리스트, 가방 3색 업그레이드 화살표. | `/bzgear, /bzbis, /내템` |
| [BayzUI - Buff & Dispel](https://www.curseforge.com/wow/addons/bayzui-buff-dispel) | 파티·공격대 직업 버프와 독·질병·저주·마법 디버프 해제를 클릭 한 번으로 시전하는 전투 안전 보조 그리드. | `/bzbd, /버프해제` |
| [BayzUI - Data](https://www.curseforge.com/wow/addons/bayzui-data) | BayzUI 애드온들이 함께 쓰는 오프라인 게임 자료 (아이템, Forever 드롭, 던전·레이드, 제조법, 퀘스트, NPC 위치). | `/bzdata` |
| [BayzUI - Druid Forms](https://www.curseforge.com/wow/addons/bayzui-druid-forms) | 단축키 하나로 물속·야외·실내·전투 상황에 맞는 드루이드 변신을 자동 선택하는 전투 안전 원버튼 변신 애드온. | `/bzdf, /드루이드` |
| [BayzUI - Dungeon Guide](https://www.curseforge.com/wow/addons/bayzui-dungeon-guide) | WoW Forever 2D/3D 던전·레이드 공략 경로, 던전 내 실시간 위치 추정·최단 경로 내비게이션, 드롭 필터, LFG 바로가기. | `/bzdg, /bzdrg, /던전` |
| [BayzUI - Error Catcher](https://www.curseforge.com/wow/addons/bayzui-error-catcher) | Lua 오류·애드온 차단·경고를 깔끔한 창에 모아 원클릭으로 복사할 수 있는 경량 오류 수집기. | `/bzerr, /오류` |
| [BayzUI - Fishing](https://www.curseforge.com/wow/addons/bayzui-fishing) | 원버튼 낚시, 자동 미끼·낚싯대 착용, 세션 통계, 어종 도감, 세계지도 낚시 포인트·물고기 떼 공유. | `/bzfish, /낚시` |
| [BayzUI - Flight Map](https://www.curseforge.com/wow/addons/bayzui-flight-map) | 비행 조련사 대화 시 다른 애드온 아이콘 없이 목적지·요금·예상 비행 시간만 깔끔하게 보여주는 전용 비행 지도. | `/bzfl, /bzflight` |
| [BayzUI - Font Changer](https://www.curseforge.com/wow/addons/bayzui-font-changer) | 게임 UI·채팅창·전투 숫자·이름표의 글꼴과 크기를 각각 자유롭게 바꾸는 다국어(한글/CJK 완벽 대응) 글꼴 변경기. | `/bzfont, /글꼴` |
| [BayzUI - Frame Mover](https://www.curseforge.com/wow/addons/bayzui-frame-mover) | 기본 게임 UI 창을 드래그로 자유롭게 이동·저장하고 Ctrl+마우스 휠로 크기를 조절하는 전투 안전 창 이동기. | `/bzmv, /bzmove, /창이동` |
| [BayzUI - Group Finder](https://www.curseforge.com/wow/addons/bayzui-group-finder) | 채팅 파티 모집 글 던전별 자동 정리, 모집 글 작성기, 관심·차단 플레이어 메모, 채팅 도배 없는 100% 무음 위상 이동. | `/bzgf, /파티찾기` |
| [BayzUI - Map Finder](https://www.curseforge.com/wow/addons/bayzui-map-finder) | 오프라인 월드맵 몬스터·NPC·퀘스트·사냥꾼 야수 검색, 서식지 히트맵, 도로 경로 안내, 시체 웨이포인트 화살표. | `/bzmf, /bzmap` |
| [BayzUI - Professions](https://www.curseforge.com/wow/addons/bayzui-professions) | 전문 기술 창 옆에 배우지 않은 전문 기술 탭을 추가해 전체 제조법·획득처·재료 용도·부캐 보유 기술을 한눈에 확인. | `/bzpr, /전문기술, /제조법` |
| [BayzUI - Quest](https://www.curseforge.com/wow/addons/bayzui-quest) | 퀘스트 추적기·지도 핀·자동 수락/완료(호위 보호), Forever Tier 0.5/1·언더마인 일일·PvP 허브·레벨업 성장 요약. | `/bzq, /bzquest` |
| [BayzUI - Tooltip](https://www.curseforge.com/wow/addons/bayzui-tooltip) | 캐릭터·NPC·아이템·주문·퀘스트 통합 스타일 툴팁, 경매장 시세·7일 추세, 장비 점수·살펴보기, 부캐 보유 수량. | `/bzt, /bztip, /툴팁` |
| [BayzUI - Translator](https://www.curseforge.com/wow/addons/bayzui-chat-translator) | 9개 언어(한·영·중·일·러·독·불·스) 실시간 채팅 번역, 와우 용어·게임 은어 사전 내장, 스팸 필터 지원. | `/bztr, /번역` |
| [BayzUI - Unit Frames](https://www.curseforge.com/wow/addons/bayzui-unit-frames) | 내 캐릭터·대상·대상의 대상·주시·소환수·파티·공격대 통합 유닛프레임, 시전바, 위협 강조, 공격대 준비 점검 창. | `/bzuf, /유닛프레임` |
| [BayzUI - Utility Bar](https://www.curseforge.com/wow/addons/bayzui-utility-bar) | 물약·음식·귀환석·전문기술·직업 보조 스킬을 자동 분류해 보여주는 깔끔한 전투 안전 유틸리티 단축바. | `/bzub, /bzbar` |
