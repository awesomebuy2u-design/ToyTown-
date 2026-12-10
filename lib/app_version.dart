import 'package:flutter/material.dart';

const toyTownVersion = '1.0.88';

void showToyTownVersion(BuildContext context) => showAboutDialog(
  context: context,
  useRootNavigator: false,
  applicationName: 'ToyTown',
  applicationVersion: '$toyTownVersion · збірка 98',
  applicationIcon: const Icon(Icons.toys, size: 40),
);
