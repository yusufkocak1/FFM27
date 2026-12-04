import 'dart:io';

import 'package:ffm_core/ffm_core.dart';

String? _source;

World loadWorld() => World.parse(_source ??= File('../../assets/data/world.json').readAsStringSync());
