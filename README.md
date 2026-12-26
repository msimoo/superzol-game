# Super Zol • Godot 4.8 / Android 64-bit

## التشغيل

شغّل Play.bat أو افتح project.godot في Godot ثم F5. اختر «مغامرة 3D» من القائمة الرئيسية. الصفان الأولان للحملة 1–8، والصف الثالث للعوالم الأصلية الأربعة بمقاطعها المتتالية. «عن المطور» يعرض Mohamed Omer Elsamani والموقع https://elsamani.gt.tc/ والهاتف 0127941569. فتح الروابط اختياري. لا يوجد نظام إعلانات.

لوحة المفاتيح تستخدم A وD أو السهمين الأفقيين للحركة، ومسافة للقفز مرتين، والسهم السفلي للدوس أو الانحناء على أرض المراحل الأصلية. J ضربة خفيفة وK ضربة قوية. على يد التحكم استخدم العصا اليسرى وA وX وY. على الهاتف استخدم الأزرار على الشاشة. اضغط P أو زر التوقف للاستراحة. اختيارات الموسيقى والمؤثرات مستقلة. إغلاق الموسيقى وحده لا يمنع سماع القتل أو الفوز.

### حدود النقل

طريقة العرض 2.5D. المنصات والأسلحة والفيزياء والإضاءة داخل فضاء ثلاثي الأبعاد. الشخصية والحراس رسوم Sprite3D متحركة من اللوحات الحالية. هيكل اللاعب مخصص لليد وليس هيكلاً تشريحياً كاملاً. مراجع GLB المستقبلية موصوفة في ASSETS.md. لم تُقَس 60 لقطة في الثانية على هاتف.

المصدر هو تصدير Buildbox 2.2.5 الموجود في مجلد Eclipse Project. يعيد python tools/import_classic.py توليد campaign/classic.json من ملفات XML وPLIST، ويفترض بقاء المجلد الأصلي في موضعه. لا حاجة إليه لتشغيل المشروع. تبقى بيانات اللعبة القديمة في مجلدها. التحويل يستعمل 55 بكسلاً لكل متر، y الموجب للأعلى، ويجمع Start والمقاطع المرقمة حسب اسمها في كل عالم. تحفظ الإحداثيات والقياسات والدوران والأشكال والسرعات ومعرّفات الربط. يطبّق Classic.gd مجسمات التصادم المحدبة، المنصات المتحركة، الفخاخ، محفزات اتجاه الحركة، المؤقتات، بعض وصلات الفيزياء، البوابات والجوائز. يحتفظ الملف أيضاً بسجلات المرايا والجسيمات والمجموعات. لا يطابق المشغّل كل خصائصها أو كل معدلات التوليد والروابط والأحداث الخاصة بمحرك Buildbox. الحركة معاد تنفيذها، وتوقيت الركض مأخوذ من بيانات الأصل. يتوفر وضع 2D السابق بالمراحل الخمس من الرئيسية.

|العالم|بداية|المقاطع حسب الترتيب|
|---|---|---|
|النيل|1395|3938، 4725، 5717، 27524، 28822|
|مروي|1629|1636، 8137، 9044، 30202|
|السافانا|1649|1656، 12363، 13647|
|سواكن|1669|1676، 15191، 15193|

## Runtime scene tree

The nodes are instantiated by GDScript. Search for the constructors in the indicated files.

    Main (Node2D, Main.gd)
      GameAudio (Node, GameAudio.gd)
        Music + pooled coin, kill1, kill2, win, lost players
      Tour (CanvasLayer 10, campaign/Tour.gd)
        Control
          Panels, labels, navigation buttons
          TouchScreenButton × 6
        Arena (Node3D, world/Arena.gd)
          WorldEnvironment
          DirectionalLight3D
          Camera3D
          CanvasLayer -3
            Backdrop (Node2D, world/Backdrop.gd)
          Hero (CharacterBody3D, combat/Hero.gd, layer 2)
            CollisionShape3D
            Sprite3D
            Skeleton3D
              RightHand (BoneAttachment3D)
                Sword (Node3D, after pickup)
            WeaponHitbox (Area3D, mask 4)
              CollisionShape3D
            AnimationPlayer (light, heavy)
            MeshInstance3D (ImmediateMesh ribbon)
          Warrior (Node3D, combat/Warrior.gd)
            Sprite3D, alert and armor props
            Hurtbox (Area3D, layer 4)
              CollisionShape3D
          Sword (RigidBody3D, combat/Sword.gd, layer 8)
            CollisionShape3D, mesh, OmniLight3D
            Area3D (mask 2) + CollisionShape3D
          StaticBody3D / AnimatableBody3D / RigidBody3D
          Path3D / PathFollow3D
          Area3D encounter locks and hazards
          CPUParticles3D impact bursts

The arena owns time, phase locks, defeat audio, physical drops and hitstop. Clip method tracks open light damage at 90–230 ms and heavy damage at 240–460 ms. Each swing remembers the victims already struck. Hurt cancels pending hits. The correct counter to a spiked helmet is a sword. Defeat a swordsman and move over the glowing blade after 320 ms. It rotates, bounces and attaches in 140 ms. Swapping replaces the old blade and restores 10, 14 or 20 uses. A strong frontal sword hit breaks a shield. In the citadel, the shield also resists stomps. A shield clash causes recoil. The 50 ms impact slowdown runs at 4 percent normal speed. Scene exit restores normal time.

## Encounter plan

|Stage|Opening|Steal arena|Platform gauntlet|Climax|
|---|---|---|---|---|
|6 Storm fortress|0–31. Rain, wind, lightning, sword patrol, collapsing span|31–53. Secure a sword and kill the spiked guard. Two elevated shelves and a pendulum|53–108. Moving raft, crosswind, falling slabs, narrow high perches, archer|108–136. Dodge the captain and strike during his blue recovery. Three hits|
|7 Royal citadel|0–34. Torchlight, dusk, duelist, moving ferry and bow fire|34–54. Take a blade, defeat armored shield bearer, avoid spiked sentry|54–118. Tailwind into fragile platforms, pendulums, headwind and moving ledges|118–150. Royal guard summons, armor breaks, increasingly fast charges and projectiles|
|8 Omdurman|0–42. Al Hattana and the supermarket|42–84. Aburoof and the post office|84–126. Al Shuhada and teaching hospital|126–168. Souq, medical center, final captain|

At the royal gate, defeat the summoned duelist and take his glowing sword. Wait for the king to turn blue, then hit him. Each successful break consumes the charge. Phase one uses a charge, phase two adds a low shot, phase three adds a descending high shot. A replacement duelist appears if the sword is lost. Side platforms let the player clear the projectiles. The portal reopens after the third break. Progress percentages are local to the current world. Checkpoints last for retries within the session.

## Editing and tests

The main campaigns read levels.json and campaign/extra.json. Hazard x, y and width are in metres. Keep the original fractional offsets. GridMap is appropriate for a future decoration pass on a 1 m grid, not for quantizing the imported gameplay geometry. Reuse one MeshLibrary with a single material per kit. Keep moving floors outside the grid. PathFollow3D provides their position, AnimatableBody3D carries the rider, and Area3D locks define the combat bounds. Set the arena floor before adding a checkpoint. Never respawn over a gap.

Run these from the project directory with the Godot 4.8 console executable substituted for godot.

    godot --headless --import
    godot --headless --script tests/tour.gd
    godot --headless --script tests/classic.gd
    godot --headless --script tests/combat.gd
    godot --headless --script tests/audio.gd
    godot --headless --script tests/screens.gd
    godot --headless --script tests/check.gd
    godot --headless --script tests/routes.gd
    godot --headless --export-debug Android ../SuperZol-Adventure-64.apk

The classic test samples each section and verifies bindings and goal detection by repositioning the player. The combat test isolates collisions and injects phase conditions. These checks do not establish a full playthrough. tests/smoke_run.gd is a diagnostic with fixed inputs which can fall or get stuck. tests/routes.gd covers the separate five-stage 2D mode only. The APK uses the existing package sd.superzol.godot, version code 2. Use a private production key for a store build.
