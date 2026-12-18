enum AccountType {
  student(
    'student',
    'Student',
    'Prepare for your JAMB exams with a guided study plan.',
  ),
  profession(
    'profession',
    'Profession',
    'Find work and opportunities across the tutorial-centre industry.',
  ),
  tutorialOwner(
    'tutorial_owner',
    'Tutorial owner',
    'Set up your tutorial centre and invite your team.',
  );

  const AccountType(this.apiValue, this.label, this.description);

  final String apiValue;
  final String label;
  final String description;
}
