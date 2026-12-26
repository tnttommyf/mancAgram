import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

const typefaces = <String, String>{
  'Manrope': 'manrope',
  'Outfit': 'outfit',
  'Urbanist': 'urbanist',
  'Cormorant Garamond': 'cormorantgaramond',
  'Playfair Display': 'playfairdisplay',
  'Cinzel': 'cinzel',
  'Lora': 'lora',
  'Crimson Pro': 'crimsonpro',
  'Libre Baskerville': 'librebaskerville',
  'Quicksand': 'quicksand',
  'Raleway': 'raleway',
  'Josefin Sans': 'josefinsans',
  'Caveat': 'caveat',
  'Dancing Script': 'dancingscript',
  'Kalam': 'kalam',
  'Baloo 2': 'baloo2',
  'Comfortaa': 'comfortaa',
  'Fredoka': 'fredoka',
  'Orbitron': 'orbitron',
  'Exo 2': 'exo2',
  'Oxanium': 'oxanium',
  'Josefin Slab': 'josefinslab',
  'Acme': 'acme',
  'Righteous': 'righteous',
  'Bodoni Moda': 'bodonimoda',
  'Marcellus': 'marcellus',
  'Prata': 'prata',
  'Courier Prime': 'courierprime',
  'Space Mono': 'spacemono',
  'IBM Plex Mono': 'ibmplexmono',
};
const typeFallback = ['Roboto', 'Apple Color Emoji', 'Noto Color Emoji'];
String typeface(Object? name) =>
    name is String && typefaces.containsKey(name) ? name : 'Roboto';

void registerFontLicenses() {
  LicenseRegistry.addLicense(() async* {
    for (final entry in typefaces.entries) {
      yield LicenseEntryWithLineBreaks([
        entry.key,
      ], await rootBundle.loadString('assets/type/${entry.value}/OFL.txt'));
    }
  });
}
