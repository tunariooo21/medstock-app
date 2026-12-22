// ARB fayllarından (lib/l10n/app_*.arb) Dart sabitlərini yaradır:
//   dart run tool/arb_gen.dart
//
// Tərcümələri yalnız ARB fayllarında dəyişin, sonra bu skripti işə salın.
import 'dart:convert';
import 'dart:io';

const _diller = ['az', 'en', 'ru'];

String _dartSetir(String s) {
  final b = StringBuffer("'");
  for (final r in s.runes) {
    switch (r) {
      case 0x5C: // \
        b.write(r'\\');
      case 0x27: // '
        b.write(r"\'");
      case 0x24: // $
        b.write(r'\$');
      case 0x0A:
        b.write(r'\n');
      case 0x0D:
        b.write(r'\r');
      case 0x09:
        b.write(r'\t');
      default:
        b.write(String.fromCharCode(r));
    }
  }
  b.write("'");
  return b.toString();
}

void main() {
  final kok = File.fromUri(Platform.script).parent.parent;
  final cixis = StringBuffer()
    ..writeln('// GENERATED FILE — əl ilə dəyişməyin.')
    ..writeln('// Mənbə: lib/l10n/app_*.arb; yenidən yaratmaq:')
    ..writeln('//   dart run tool/arb_gen.dart')
    ..writeln();

  final acarlar = <String>{};
  final cedveller = <String, Map<String, String>>{};

  for (final dil in _diller) {
    final fayl = File('${kok.path}/lib/l10n/app_$dil.arb');
    if (!fayl.existsSync()) {
      stderr.writeln('Tapılmadı: ${fayl.path}');
      exit(1);
    }
    final xam = jsonDecode(fayl.readAsStringSync()) as Map<String, dynamic>;
    final cedvel = <String, String>{};
    for (final e in xam.entries) {
      if (e.key.startsWith('@')) continue;
      if (e.value is! String) {
        stderr.writeln('$dil: ${e.key} mətni String deyil');
        exit(1);
      }
      cedvel[e.key] = e.value as String;
      if (dil == 'az') acarlar.add(e.key);
    }
    cedveller[dil] = cedvel;
  }

  // Bütün dillərdə eyni açar dəsti olmalıdır.
  var xeta = false;
  for (final dil in _diller) {
    final cedvel = cedveller[dil]!;
    for (final a in acarlar) {
      if (!cedvel.containsKey(a)) {
        stderr.writeln('$dil dilində açar yoxdur: $a');
        xeta = true;
      }
    }
    for (final a in cedvel.keys) {
      if (!acarlar.contains(a)) {
        stderr.writeln('$dil dilində artıq açar: $a');
        xeta = true;
      }
    }
  }
  if (xeta) exit(1);

  final adlar = {'az': 'arbAz', 'en': 'arbEn', 'ru': 'arbRu'};
  for (final dil in _diller) {
    final cedvel = cedveller[dil]!;
    cixis.writeln(
      'const Map<String, String> ${adlar[dil]} = <String, String>{',
    );
    for (final a in acarlar) {
      cixis.writeln('  ${_dartSetir(a)}: ${_dartSetir(cedvel[a]!)},');
    }
    cixis.writeln('};');
    cixis.writeln();
  }

  final hedef = File('${kok.path}/lib/arb_data.g.dart');
  hedef.writeAsStringSync(cixis.toString());
  stdout.writeln(
    '${hedef.path} yazıldı: ${acarlar.length} açar × ${_diller.length} dil',
  );
}
