class User {
  final String id;
  final String firstName;
  final String lastName;
  final int age;
  final String? description;
  final String? imageUrl;
  final String? location;
  final String? email;
  final String? phone;

  User({
    required this.id,
    required this.firstName,
    required this.lastName,
    required this.age,
    this.description,
    this.imageUrl,
    this.location,
    this.email,
    this.phone,
  });

  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      id: json['id']?.toString() ?? '',
      firstName: json['firstName'] ?? json['first_name'] ?? '',
      lastName: json['lastName'] ?? json['last_name'] ?? '',
      age: json['age'] ?? 0,
      description: json['description'] ?? json['bio'] ?? json['about'],
      imageUrl: json['imageUrl'] ?? json['image_url'] ?? json['photoUrl'] ?? json['photo_url'],
      location: json['location'] ?? json['city'],
      email: json['email'],
      phone: json['phone'] ?? json['phoneNumber'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'firstName': firstName,
      'lastName': lastName,
      'age': age,
      if (description != null) 'description': description,
      if (description != null) 'bio': description,
      if (imageUrl != null) 'imageUrl': imageUrl,
      if (location != null) 'location': location,
      if (email != null) 'email': email,
      if (phone != null) 'phone': phone,
    };
  }

  String get fullName => '$firstName $lastName';
}

