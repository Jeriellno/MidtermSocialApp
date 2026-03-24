// models/user_model.dart
enum Gender { male, female }

class User {
  final String id;
  final String email;
  final String name;
  final String headline;
  final String location;
  final String industry;
  final String about;
  final String? avatarUrl;
  final String experience;
  final String education;
  final String skills;
  final int profileViews;
  final Gender gender;
  final List<String> connections;
  final List<String> connectionRequests;
  final List<String> sentConnectionRequests;

  const User({
    required this.id,
    required this.email,
    required this.name,
    required this.gender,
    this.headline = '',
    this.location = '',
    this.industry = '',
    this.about = '',
    this.avatarUrl,
    this.experience = '',
    this.education = '',
    this.skills = '',
    this.profileViews = 0,
    this.connections = const [],
    this.connectionRequests = const [],
    this.sentConnectionRequests = const [],
  });

  User copyWith({
    String? id,
    String? email,
    String? name,
    String? headline,
    String? location,
    String? industry,
    String? about,
    Gender? gender,
    String? avatarUrl,
    String? experience,
    String? education,
    String? skills,
    int? profileViews,
    List<String>? connections,
    List<String>? connectionRequests,
    List<String>? sentConnectionRequests,
  }) {
    return User(
      id: id ?? this.id,
      email: email ?? this.email,
      name: name ?? this.name,
      headline: headline ?? this.headline,
      location: location ?? this.location,
      industry: industry ?? this.industry,
      about: about ?? this.about,
      gender: gender ?? this.gender,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      experience: experience ?? this.experience,
      education: education ?? this.education,
      skills: skills ?? this.skills,
      profileViews: profileViews ?? this.profileViews,
      connections: connections ?? this.connections,
      connectionRequests: connectionRequests ?? this.connectionRequests,
      sentConnectionRequests:
          sentConnectionRequests ?? this.sentConnectionRequests,
    );
  }

  // Convert User object to Map for Firestore
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'email': email,
      'name': name,
      'headline': headline,
      'location': location,
      'industry': industry,
      'about': about,
      'avatarUrl': avatarUrl,
      'experience': experience,
      'education': education,
      'skills': skills,
      'profileViews': profileViews,
      'gender': gender.toString().split('.').last, // 'male' or 'female'
      'connections': connections,
      'connectionRequests': connectionRequests,
      'sentConnectionRequests': sentConnectionRequests,
    };
  }

  // Create User object from Firestore Map
  factory User.fromMap(Map<String, dynamic> map, String id) {
    return User(
      id: id,
      email: map['email'] ?? '',
      name: map['name'] ?? '',
      gender: map['gender'] == 'male' ? Gender.male : Gender.female,
      headline: map['headline'] ?? '',
      location: map['location'] ?? '',
      industry: map['industry'] ?? '',
      about: map['about'] ?? '',
      avatarUrl: map['avatarUrl'],
      experience: map['experience'] ?? '',
      education: map['education'] ?? '',
      skills: map['skills'] ?? '',
      profileViews: map['profileViews'] ?? 0,
      connections: List<String>.from(map['connections'] ?? []),
      connectionRequests: List<String>.from(map['connectionRequests'] ?? []),
      sentConnectionRequests:
          List<String>.from(map['sentConnectionRequests'] ?? []),
    );
  }
}
