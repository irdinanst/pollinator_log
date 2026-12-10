import 'dart:convert';

import 'species_info.dart';

// Starting rows, inserted ONCE when the database is first created
// (DatabaseHelper._onCreate). After that, the app only reads them
// from the database. Sightings start empty: the user adds their own.

const _path = 'assets/illustrations';

/// Rows for the pollinator_groups table (used by the Guide).
const List<Map<String, Object?>> seedGroups = [
  {
    'name': 'Bee',
    'label': 'Bees',
    'malay_name': 'Lebah & Kelulut',
    'drawing': '$_path/bee.svg',
    'diagram': '$_path/bee_anatomy.svg',
    'tint': 0xFFFFE6A3,
    'examples': 'Asian honey bee (Apis cerana), stingless bee / kelulut '
        '(Heterotrigona itama)',
    'tips': 'Two pairs of wings and long antennae\n'
        'Often carry yellow pollen on their back legs\n'
        'Kelulut are small, dark and do not sting',
    'sort_order': 1,
  },
  {
    'name': 'Butterfly',
    'label': 'Butterflies',
    'malay_name': 'Rama-rama',
    'drawing': '$_path/butterfly.svg',
    'diagram': '$_path/butterfly_anatomy.svg',
    'tint': 0xFFFBDCCB,
    'examples': 'Common Birdwing (Troides helena), Plain Tiger '
        '(Danaus chrysippus)',
    'tips': 'Active on sunny days\n'
        'Antennae end in a small knob\n'
        'Usually rest with wings closed upright',
    'sort_order': 2,
  },
  {
    'name': 'Moth',
    'label': 'Moths',
    'malay_name': 'Kupu-kupu',
    'drawing': '$_path/moth.svg',
    'diagram': '$_path/moth_anatomy.svg',
    'tint': 0xFFEDE1D2,
    'examples': 'Hawk moths (family Sphingidae)',
    'tips': 'Most fly at night\n'
        'Feathery or thin antennae with no knob\n'
        'Rest with wings held flat',
    'sort_order': 3,
  },
  {
    'name': 'Fly',
    'label': 'Flies',
    'malay_name': 'Lalat',
    'drawing': '$_path/hoverfly.svg',
    'diagram': '$_path/hoverfly_anatomy.svg',
    'tint': 0xFFD9EDD3,
    'examples': 'Hoverflies (family Syrphidae)',
    'tips': 'Only one pair of wings\n'
        'Can hover still in the air\n'
        'Short antennae and very large eyes',
    'sort_order': 4,
  },
  {
    'name': 'Bird',
    'label': 'Birds',
    'malay_name': 'Burung kelicap',
    'drawing': '$_path/sunbird.svg',
    'diagram': '$_path/sunbird_anatomy.svg',
    'tint': 0xFFD6E7F5,
    'examples': 'Olive-backed sunbird (Cinnyris jugularis)',
    'tips': 'Long, thin, curved bill\n'
        'Visits hibiscus and banana flowers\n'
        'Males have a dark blue throat',
    'sort_order': 5,
  },
  {
    'name': 'Bat',
    'label': 'Bats',
    'malay_name': 'Kelawar',
    'drawing': '$_path/bat.svg',
    'diagram': '$_path/bat_anatomy.svg',
    'tint': 0xFFE3DCEA,
    'examples': 'Cave nectar bat (Eonycteris spelaea)',
    'tips': 'Feed at night on large flowers\n'
        'Pollinate durian and petai\n'
        'Long snout and long tongue',
    'sort_order': 6,
  },
];

// Which group each species_info entry belongs to.
const _groupOf = {
  'honeybee': 'Bee',
  'kelulut': 'Bee',
  'Fly': 'Fly',
  'Butterfly': 'Butterfly',
  'Bird': 'Bird',
  'Moth': 'Moth',
  'Bat': 'Bat',
};

/// Rows for the species table, built from species_info.dart.
/// Lists (facts, body parts, plants) are stored as JSON text,
/// because a SQLite column cannot hold a list.
List<Map<String, Object?>> seedSpecies() {
  return speciesInfo.entries.map((entry) {
    final s = entry.value;
    return <String, Object?>{
      'common_name': s.name,
      'scientific_name': s.scientificName,
      'group_name': _groupOf[entry.key],
      'description': s.description,
      'drawing': s.drawing,
      'flower': s.flower,
      'diagram': s.diagram,
      'emoji': s.emoji,
      'facts': jsonEncode(
          [for (final f in s.facts) {'value': f.value, 'label': f.label}]),
      'body_parts': jsonEncode(
          [for (final b in s.bodyParts) {'name': b.name, 'detail': b.detail}]),
      'plants': jsonEncode(s.plants),
    };
  }).toList();
}
