# World of Warcraft Forever

Install the packaged `PitBull4` folder in `_forever_/Interface/AddOns`. The client selects `PitBull4_Camelot.toc`, which targets interface `16001`. Existing PitBull profiles use the same `PitBull4DB` saved variable.

To show the five-second mana regeneration delay, open `/pitbull`, select **Modules**, and enable **Mana spark**. The spark travels across the player's primary or alternate mana bar for five seconds after a successful cast with a reported mana cost. It estimates the delay from the spell cost reported by the client.

To customize aura borders, open the layout's **Aura → Borders → Border appearance** settings. Select **Solid border** for buffs, debuffs, or weapon enchants, then choose a thickness from 0 to 3 pixels and a color with opacity. Choose **None** or set thickness to 0 for cropped icons without the Blizzard dispel outline or cooldown flash. The **Default** style uses the layout's existing border settings. These controls apply while the native renderer is active.

The Forever runtime is based on [Rumorix/PitBull4-Forever v064](https://github.com/Rumorix/PitBull4-Forever). Its client-specific files live under `Forever/`. The load manifest reuses shared files and the existing packaged libraries wherever possible. Forever uses LuaTexts for unit text.

Choose **Blizzard dispel colors** to use Blizzard's color for each dispel type, then set the outline thickness from 0 to 3 pixels. Auras without a dispel type appear without an outline in this mode.

Weapon enchants have no dispel type. Their border uses its own foreground edges inside the icon. Under **Aura → Borders**, select **Current border → Weapon enchants**, enable it and choose **Custom color** or **Weapon quality**. The latter uses the equipped weapon’s quality when available, otherwise neutral gray. In Border appearance, the weapon-specific **Weapon quality** style replaces the old Blizzard dispel option. This applies to native item-enchantment slots, not imbues presented by the client as ordinary buffs.
