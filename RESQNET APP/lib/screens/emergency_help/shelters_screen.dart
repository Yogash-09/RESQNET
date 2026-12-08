import 'package:flutter/material.dart';

import 'nearby_places_screen.dart';

class SheltersScreen extends StatelessWidget {
  const SheltersScreen({super.key});

  @override
  Widget build(BuildContext context) => const NearbyPlacesScreen(
        title: 'Nearby Shelters',
        kinds: ['shelter', 'safe'],
        isShelter: true,
      );
}
