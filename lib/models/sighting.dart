/// One pollinator sighting.
///
/// In the database, a sighting row only stores species_id. The species
/// name, scientific name and group come from the species table (JOIN),
/// so they are filled in by fromMap when the sighting is read back.
class Sighting {
  final int? id;           // null until the database gives it an id
  final int? speciesId;    // species.id (foreign key)
  final int? userId;       // users.id (foreign key), null if not logged in
  final String species;
  final String scientificName;
  final String group;      // Bee, Butterfly, Moth, Fly, Bird, Bat
  final int count;
  final String plant;
  final String location;
  final DateTime dateTime;
  final String notes;
  final bool verified;     // "Verified" or "Needs ID"
  final String? imagePath; // file path of the sighting's photo
  final double? latitude;  // from "Use my location", for the map
  final double? longitude;

  const Sighting({
    this.id,
    this.speciesId,
    this.userId,
    required this.species,
    required this.scientificName,
    required this.group,
    required this.count,
    required this.plant,
    required this.location,
    required this.dateTime,
    this.notes = '',
    this.verified = false,
    this.imagePath,
    this.latitude,
    this.longitude,
  });

  /// Turns a sighting into a row for the sightings table.
  /// Only columns of the sightings table go in here.
  Map<String, Object?> toMap() {
    return {
      if (id != null) 'id': id, // no id = let SQLite create one
      'user_id': userId,
      'species_id': speciesId,
      'count': count,
      'plant': plant,
      'location': location,
      'date_time': dateTime.toIso8601String(), // SQLite has no date type
      'notes': notes,
      'verified': verified ? 1 : 0,            // SQLite has no bool type
      'image_path': imagePath,
      'latitude': latitude,
      'longitude': longitude,
    };
  }

  /// Builds a sighting from a row of the JOIN query
  /// (sightings columns + common_name, scientific_name, group_name).
  factory Sighting.fromMap(Map<String, Object?> map) {
    return Sighting(
      id: map['id'] as int?,
      speciesId: map['species_id'] as int?,
      userId: map['user_id'] as int?,
      species: map['common_name'] as String? ?? '',
      scientificName: map['scientific_name'] as String? ?? '',
      group: map['group_name'] as String? ?? 'Bee',
      count: map['count'] as int,
      plant: map['plant'] as String,
      location: map['location'] as String,
      dateTime: DateTime.parse(map['date_time'] as String),
      notes: map['notes'] as String? ?? '',
      verified: (map['verified'] as int? ?? 0) == 1,
      imagePath: map['image_path'] as String?,
      latitude: (map['latitude'] as num?)?.toDouble(),
      longitude: (map['longitude'] as num?)?.toDouble(),
    );
  }

  /// A copy with some values changed (used to attach ids and the photo).
  Sighting copyWith({int? id, int? speciesId, int? userId, String? imagePath}) {
    return Sighting(
      id: id ?? this.id,
      speciesId: speciesId ?? this.speciesId,
      userId: userId ?? this.userId,
      species: species,
      scientificName: scientificName,
      group: group,
      count: count,
      plant: plant,
      location: location,
      dateTime: dateTime,
      notes: notes,
      verified: verified,
      imagePath: imagePath ?? this.imagePath,
      latitude: latitude,
      longitude: longitude,
    );
  }
}
