const String cnNetworkConfigUrl =
    r"https://ak-conf.hypergryph.com/config/prod/official/network_config";

const List<List<String>> spriteBundlePaths = [
  ['spritepack', 'char_portrait'],
  ['arts', 'dynchars'],
  ['chararts'],
  ['skinpack'],
  ['spritepack', 'building_ui_buff_skills'],
  ['spritepack', 'icon_enemies'],
  ['spritepack', 'skill_icons'],
  ['spritepack', 'ui_brand_image_hub'],
  ['spritepack', 'ui_camp_logo'],
  ['spritepack', 'ui_char_avatar'],
  ['spritepack', 'ui_equip'],
  ['spritepack', 'ui_sub_profession_icon'],
  ['spritepack', 'ui_uniequip_color_shining'],
  ['spritepack', 'ui_item_icons'],
  ['spritepack', 'ui_roguelike_topic_item'],
  // AVG story art. `bg` and `imgs` are the legacy grouped bundles for
  // backgrounds and CGs; `backgrounds` and `images` are the newer per-asset
  // bundles. Both feed the same public folders.
  ['avg', 'characters'],
  ['avg', 'backgrounds'],
  ['avg', 'bg'],
  ['avg', 'images'],
  ['avg', 'imgs'],
  ['avg', 'items'],
  ['avg', 'effects'],
  ['arts', 'dynavatars'],
];

const String tmpDir = 'tmp';
const String bundlesDir = 'bundles';
const String assetsDir = 'assets';

const String branchName = 'assets';
