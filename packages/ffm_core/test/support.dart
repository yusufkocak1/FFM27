import 'dart:io';

import 'package:ffm_core/ffm_core.dart';

World? _world;

World loadWorld() => _world ??= World.parse(File('../../assets/data/world.json').readAsStringSync());
