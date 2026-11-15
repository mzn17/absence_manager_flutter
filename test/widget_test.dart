import 'package:absence_manager/models/people.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('AppProfile calcule le nom complet et les initiales', () {
    const profile = AppProfile(
      id: '1',
      nom: 'Dupont',
      prenom: 'Marie',
      email: 'marie.dupont@example.com',
      role: 'etudiant',
    );

    expect(profile.fullNameOf, 'Marie Dupont');
    expect(profile.initialsText, 'MD');
  });
}
