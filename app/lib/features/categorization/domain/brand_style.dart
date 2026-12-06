import 'package:hisaab/features/categorization/domain/brand_logos.dart';

/// A payee's brand: its bundled logo (or a monogram when none is bundled)
/// and its colour, which the row's amount takes (FR-09-34).
class BrandStyle {
  /// Creates a style.
  const BrandStyle({required this.label, required this.color, this.logoKey});

  /// Logo key (`assets/logos/<key>.webp`), or null for a monogram.
  final String? logoKey;

  /// Brand name; its first letter is the monogram.
  final String label;

  /// Brand colour, ARGB.
  final int color;
}

/// Brand colours of the bundled logos, ARGB (FR-09-34).
const Map<String, int> brandColors = {
  // E-commerce
  'flipkart': 0xFFF7C600,
  'amazon': 0xFFFF9900,
  'amazonpay': 0xFFFF9900,
  'meesho': 0xFF9F2089,
  'myntra': 0xFFFF3F6C,
  'ajio': 0xFF2D4059,
  'nykaa': 0xFFFC2779,
  'tatacliq': 0xFFD6196E,
  'jiomart': 0xFF0078AD,
  'croma': 0xFF00B5A5,
  'lenskart': 0xFF00BAC6,
  'decathlon': 0xFF0082C3,
  'ikea': 0xFF0058A3,
  'pepperfry': 0xFFF26B21,
  // Food and quick commerce
  'swiggy': 0xFFFC8019,
  'instamart': 0xFFFC8019,
  'zomato': 0xFFE23744,
  'blinkit': 0xFFF8CB46,
  'zepto': 0xFF5E2B97,
  'bigbasket': 0xFF84C225,
  'dmart': 0xFF00843D,
  'dominos': 0xFF006491,
  'kfc': 0xFFE4002B,
  'mcdonalds': 0xFFFFC72C,
  'starbucks': 0xFF00704A,
  'pizzahut': 0xFFEE3124,
  'burgerking': 0xFFD62300,
  'eatsure': 0xFF6C3FC5,
  'box8': 0xFFF26522,
  'haldirams': 0xFFD22630,
  'ccd': 0xFFB91C1C,
  // Payments
  'phonepe': 0xFF5F259F,
  'gpay': 0xFF1A73E8,
  'paytm': 0xFF00BAF2,
  'bhim': 0xFF00796B,
  'cred': 0xFF6B6B6B,
  'razorpay': 0xFF3395FF,
  // Travel
  'irctc': 0xFF213D77,
  'makemytrip': 0xFFEB2226,
  'goibibo': 0xFFEC6A27,
  'yatra': 0xFFEE3124,
  'ixigo': 0xFFEE6A2C,
  'cleartrip': 0xFFFF4F17,
  'redbus': 0xFFD84E55,
  'easemytrip': 0xFF00A3E0,
  'indigo': 0xFF1B2A8C,
  'airindia': 0xFFE31837,
  'vistara': 0xFF5A2D4E,
  'spicejet': 0xFFE31E24,
  'oyo': 0xFFEE2E24,
  'airbnb': 0xFFFF5A5F,
  'booking': 0xFF003580,
  // Movies and entertainment
  'bookmyshow': 0xFFC4242B,
  'pvr': 0xFF1E1E5C,
  'netflix': 0xFFE50914,
  'primevideo': 0xFF00A8E1,
  'hotstar': 0xFF1F80E0,
  'spotify': 0xFF1DB954,
  'youtube': 0xFFFF0000,
  'sonyliv': 0xFF4A4A8A,
  'zee5': 0xFF8230C6,
  'gaana': 0xFFE72C30,
  // Rides
  'ola': 0xFFB6D118,
  'uber': 0xFF4D4D4D,
  'rapido': 0xFFF9C700,
  'zoomcar': 0xFF6DBE45,
  // Telecom
  'jio': 0xFF0F3CC9,
  'airtel': 0xFFE40000,
  'vi': 0xFFEE1C25,
  // Investing and insurance
  'zerodha': 0xFF387ED1,
  'groww': 0xFF00B386,
  'upstox': 0xFF6B3FA0,
  'indmoney': 0xFF1B1B3A,
  'kuvera': 0xFF2F80ED,
  'policybazaar': 0xFF0067B0,
  'lic': 0xFF00539B,
  'acko': 0xFF7B2FF7,
  'digit': 0xFFFD8100,
  // Health and education
  'pharmeasy': 0xFF10847E,
  '1mg': 0xFFFF6F61,
  'apollo': 0xFF00A19B,
  'netmeds': 0xFF16A34A,
  'practo': 0xFF14BEF0,
  'unacademy': 0xFF08BD80,
  'coursera': 0xFF0056D2,
  'udemy': 0xFFA435F0,
  // Fuel
  'hpcl': 0xFF1E5AA8,
  'iocl': 0xFFF37021,
  'bpcl': 0xFFFDC400,
  'shell': 0xFFFBCE07,
  // Banks and issuers
  'hdfc': 0xFF004C8F,
  'icici': 0xFFF58220,
  'sbi': 0xFF1C4F9C,
  'sbicard': 0xFF1C4F9C,
  'axis': 0xFF97144D,
  'kotak': 0xFFED1C24,
  'yes': 0xFF0F4D9A,
};

/// Brands with no bundled logo: a monogram in the brand colour (FR-09-34).
const List<(String, String, int)> _monograms = [
  (r'namma\s*yatri', 'Namma Yatri', 0xFFF9A825),
  ('magicpin', 'Magicpin', 0xFF7B1FA2),
  (r'\bdistrict\b', 'District', 0xFFE23744),
  (r'\bnavi\b', 'Navi', 0xFF1E88E5),
  (r'angel\s*(one|broking)', 'Angel One', 0xFFEE6B2F),
  (r'paytm\s*money', 'Paytm Money', 0xFF00B9F5),
  (r'bajaj\s*(finserv|finance)', 'Bajaj Finserv', 0xFF005BAC),
  (r'byju.?s|think\s*and\s*learn', "Byju's", 0xFF813588),
  (r'physics\s*wallah|physicswallah', 'PhysicsWallah', 0xFF3D5AFE),
  (r'\bondc\b', 'ONDC', 0xFF2E7D32),
  (r'dmart\s*ready', 'DMart Ready', 0xFF00843D),
];

/// Looks up the brand of a payee (FR-09-34). Pure.
abstract final class BrandStyles {
  static final List<(RegExp, String, int)> _mono = [
    for (final (p, l, c) in _monograms) (RegExp(p, caseSensitive: false), l, c),
  ];

  /// The brand of [merchant] or [upiId], or null when it is no known brand.
  static BrandStyle? of(String? merchant, [String? upiId]) {
    for (final name in [merchant, upiId]) {
      if (name == null || name.trim().isEmpty) continue;
      final key = BrandLogos.merchant(name);
      if (key != null) {
        final c = brandColors[key];
        if (c != null) {
          return BrandStyle(logoKey: key, label: merchant ?? name, color: c);
        }
      }
      for (final (re, label, color) in _mono) {
        if (re.hasMatch(name)) return BrandStyle(label: label, color: color);
      }
    }
    return null;
  }
}
