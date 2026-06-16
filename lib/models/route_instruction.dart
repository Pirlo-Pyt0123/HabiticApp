class RouteInstruction {
  final String bleCommand; // NAV:IZQ | NAV:DER | NAV:RECTO | NAV:LLEGADA
  final String description;
  final int distanceMeters;
  final double latitude;
  final double longitude;

  const RouteInstruction({
    required this.bleCommand,
    required this.description,
    required this.distanceMeters,
    required this.latitude,
    required this.longitude,
  });

  String get directionLabel {
    switch (bleCommand) {
      case 'NAV:IZQ':
        return 'Girar a la izquierda';
      case 'NAV:DER':
        return 'Girar a la derecha';
      case 'NAV:LLEGADA':
        return '¡Has llegado!';
      default:
        return 'Seguir recto';
    }
  }
}
