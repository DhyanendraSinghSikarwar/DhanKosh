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
  // Apparel and lifestyle
  (r'reliance\s*trends|\btrends\b', 'Reliance Trends', 0xFFD81B60),
  (r'reliance\s*(digital|retail|smart|fresh)', 'Reliance Retail', 0xFF1565C0),
  ('pantaloons', 'Pantaloons', 0xFFE53935),
  (r'\blifestyle\b(?!\s*(bill|store credit))', 'Lifestyle', 0xFFF9A825),
  (r'\bwestside\b', 'Westside', 0xFF3E2723),
  (r'\bzudio\b', 'Zudio', 0xFF212121),
  (r'v[\s-]*mart|vishal\s*mega', 'V-Mart', 0xFFE53935),
  (r'max\s*fashion|\bmax\s*retail', 'Max Fashion', 0xFFFFB300),
  (r'shoppers?\s*stop', 'Shoppers Stop', 0xFF212121),
  (r'h\s*&\s*m\b|\bh and m\b', 'H&M', 0xFFE50010),
  (r'\bzara\b', 'Zara', 0xFF212121),
  (r'\buniqlo\b', 'Uniqlo', 0xFFE60012),
  ('levi.?s', "Levi's", 0xFFC41230),
  (r'\bpuma\b', 'Puma', 0xFF212121),
  (r'\bnike\b', 'Nike', 0xFF212121),
  ('adidas', 'Adidas', 0xFF212121),
  (r'bata\b', 'Bata', 0xFFE53935),
  ('woodland', 'Woodland', 0xFF2E7D32),
  (
    r'allen\s*solly|van\s*heusen|peter\s*england|louis\s*philippe',
    'Aditya Birla Fashion',
    0xFF283593
  ),
  ('fabindia', 'Fabindia', 0xFFB71C1C),
  (r'biba\b', 'Biba', 0xFFAD1457),
  (r'\bw\s+for\s+woman', 'W', 0xFFAD1457),
  ('raymond', 'Raymond', 0xFF1A237E),
  ('manyavar', 'Manyavar', 0xFF8E24AA),
  (r'\bjockey\b', 'Jockey', 0xFFD32F2F),
  (r'\bfirstcry\b', 'FirstCry', 0xFFF57C00),
  (r'\bhamleys\b', 'Hamleys', 0xFFD32F2F),
  // Jewellery
  ('tanishq', 'Tanishq', 0xFF8D6E63),
  (r'malabar\s*gold', 'Malabar Gold', 0xFFB8860B),
  (r'kalyan\s*jewel', 'Kalyan Jewellers', 0xFFB71C1C),
  ('joyalukkas', 'Joyalukkas', 0xFFB8860B),
  ('caratlane', 'CaratLane', 0xFF8E24AA),
  ('bluestone', 'BlueStone', 0xFF1565C0),
  (r'senco\s*gold|pc\s*jeweller|\btbz\b', 'Jeweller', 0xFFB8860B),
  // Electronics and home
  (r'reliance\s*digital', 'Reliance Digital', 0xFFE53935),
  (r'vijay\s*sales', 'Vijay Sales', 0xFFE53935),
  (r'poorvika|sangeetha\s*mobiles', 'Mobile retail', 0xFF1565C0),
  (r'apple\s*(store|india)', 'Apple', 0xFF212121),
  (r'\bsamsung\b', 'Samsung', 0xFF1428A0),
  (r'\bmi\s*(store|home)|xiaomi', 'Xiaomi', 0xFFFF6900),
  ('oneplus', 'OnePlus', 0xFFEB0029),
  (r'boat\s*(lifestyle)?\b', 'boAt', 0xFFE53935),
  (r'urban\s*company|urbanclap', 'Urban Company', 0xFF212121),
  (r'home\s*centre|homecentre', 'Home Centre', 0xFF6A1B9A),
  (r'\bhome\s*town\b|hometown', 'HomeTown', 0xFFE65100),
  (r'godrej\s*interio', 'Godrej Interio', 0xFF00695C),
  ('wakefit', 'Wakefit', 0xFF1976D2),
  ('sleepwell|duroflex|sleepyhead', 'Mattress', 0xFF3949AB),
  // Food and beverage
  (r'barbeque\s*nation', 'Barbeque Nation', 0xFFD32F2F),
  (r'subway\b', 'Subway', 0xFF2E7D32),
  ('wendy', "Wendy's", 0xFFE2203D),
  (r'taco\s*bell', 'Taco Bell', 0xFF702082),
  ('baskin|dunkin', 'Baskin Robbins', 0xFFE91E63),
  (r'\bbarista\b', 'Barista', 0xFF6D4C41),
  ('chaayos', 'Chaayos', 0xFF2E7D32),
  (r'chai\s*point', 'Chai Point', 0xFF00796B),
  (r'third\s*wave', 'Third Wave', 0xFF212121),
  (r'blue\s*tokai', 'Blue Tokai', 0xFF1565C0),
  ('theobroma', 'Theobroma', 0xFF5D4037),
  (r'wow!?\s*momo', 'Wow Momo', 0xFFF57C00),
  (r'faasos|behrouz|oven\s*story|lunchbox', 'Rebel Foods', 0xFFD32F2F),
  (r'biryani\s*by\s*kilo', 'Biryani By Kilo', 0xFFE65100),
  ('bikanervala|bikaji', 'Bikanervala', 0xFFD32F2F),
  (r'sagar\s*ratna|saravana|MTR\b', 'South Indian', 0xFF2E7D32),
  (r'natural.?s\s*ice|naturals', 'Naturals', 0xFF43A047),
  (r'\bamul\b', 'Amul', 0xFFD32F2F),
  (r'mother\s*dairy', 'Mother Dairy', 0xFF1565C0),
  (r'licious|freshtohome|fresh\s*to\s*home', 'Fresh meat', 0xFFD32F2F),
  (r'country\s*delight|milkbasket', 'Dairy delivery', 0xFF2E7D32),
  (
    r'more\s*(retail|supermarket)|big\s*bazaar|spencer',
    'Supermarket',
    0xFFE65100
  ),
  (
    r'star\s*bazaar|nature.?s\s*basket|ratnadeep|easyday',
    'Supermarket',
    0xFF1565C0
  ),
  (r'reliance\s*(fresh|smart)', 'Reliance Smart', 0xFF2E7D32),
  // Health, beauty, fitness
  ('medplus', 'MedPlus', 0xFF2E7D32),
  (r'wellness\s*forever|frank\s*ross', 'Pharmacy', 0xFF00897B),
  (r'dr\.?\s*lal|lal\s*path', 'Dr Lal PathLabs', 0xFFD32F2F),
  ('thyrocare|metropolis|redcliffe|healthians', 'Diagnostics', 0xFF1565C0),
  (r'fortis|manipal|max\s*healthcare|narayana|medanta', 'Hospital', 0xFFD32F2F),
  (r'cult\.?fit|cure\.?fit', 'Cult.fit', 0xFFFF3278),
  (r'gold.?s\s*gym|anytime\s*fitness', 'Gym', 0xFFFFB300),
  (
    r'\bnaturals\s*salon|lakme\s*salon|jawed\s*habib|green\s*trends',
    'Salon',
    0xFFAD1457
  ),
  ('sephora', 'Sephora', 0xFF212121),
  ('purplle', 'Purplle', 0xFF8E24AA),
  (r'mamaearth|honasa|plum\s*goodness', 'Honasa', 0xFF2E7D32),
  (r'the\s*man\s*company|bombay\s*shaving', 'Grooming', 0xFF212121),
  // Auto and fuel
  (r'nayara|jio.?bp|essar\s*oil', 'Fuel', 0xFF1565C0),
  (r'fastag|\bnetc\b', 'FASTag', 0xFFE65100),
  (r'maruti|nexa\b', 'Maruti Suzuki', 0xFF1565C0),
  ('hyundai', 'Hyundai', 0xFF002C5F),
  (r'tata\s*motors', 'Tata Motors', 0xFF1565C0),
  ('mahindra', 'Mahindra', 0xFFD32F2F),
  (
    r'bajaj\s*auto|hero\s*moto|tvs\s*motor|\bhonda\b',
    'Two-wheeler',
    0xFFD32F2F
  ),
  (r'ather\b|ola\s*electric', 'EV', 0xFF2E7D32),
  ('cars24|spinny|cardekho', 'Cars', 0xFF6A1B9A),
  (r'\bbounce\b|\byulu\b|\bvogo\b', 'Bike rental', 0xFFF9A825),
  (r'park\+|park\s*plus', 'Park+', 0xFF1565C0),
  // Utilities, telecom, broadband
  ('bsnl|mtnl', 'BSNL', 0xFF1565C0),
  (
    r'act\s*fibernet|hathway|excitel|tata\s*play\s*fiber|you\s*broadband',
    'Broadband',
    0xFFE65100
  ),
  (r'tata\s*(play|sky)|dish\s*tv|d2h|sun\s*direct', 'DTH', 0xFFD32F2F),
  (
    r'tata\s*power|adani\s*(electricity|energy)|bescom|msedcl|torrent\s*power|bses|cesc|tneb|tangedco|kseb|uppcl',
    'Electricity',
    0xFFF9A825
  ),
  (
    r'indane|bharat\s*gas|hp\s*gas|mahanagar\s*gas|\bmgl\b|\bigl\b|adani\s*gas',
    'Gas',
    0xFFE65100
  ),
  (r'bwssb|jal\s*board|water\s*(board|supply)', 'Water', 0xFF1565C0),
  // Education
  (r'vedantu|toppr|allen\s*career|aakash', 'Coaching', 0xFF1565C0),
  (
    r'upgrad|simplilearn|great\s*learning|scaler|coding\s*ninjas',
    'Upskilling',
    0xFFD32F2F
  ),
  ('duolingo', 'Duolingo', 0xFF58CC02),
  ('linkedin', 'LinkedIn', 0xFF0A66C2),
  // Digital, apps, subscriptions
  (r'google\s*(play|one|cloud)', 'Google', 0xFF4285F4),
  (r'apple\.com|itunes|icloud', 'Apple', 0xFF212121),
  (r'microsoft|xbox|office\s*365', 'Microsoft', 0xFF00A4EF),
  ('openai|chatgpt', 'OpenAI', 0xFF10A37F),
  (r'anthropic|claude\.ai', 'Anthropic', 0xFFD97757),
  (r'\badobe\b', 'Adobe', 0xFFFA0F00),
  (r'\bcanva\b', 'Canva', 0xFF00C4CC),
  (r'\bnotion\b', 'Notion', 0xFF212121),
  (r'github|digitalocean|\baws\b|amazon\s*web', 'Cloud', 0xFF212121),
  (r'dream11|mpl\b|my11circle|winzo', 'Gaming', 0xFFD32F2F),
  (r'\bsteam\b|playstation|nintendo|epic\s*games', 'Gaming', 0xFF1565C0),
  (
    r'jiocinema|jiosaavn|wynk|apple\s*music|audible|kindle',
    'Media',
    0xFF6A1B9A
  ),
  (
    r'tinder|bumble|shaadi|jeevansathi|bharat\s*matrimony',
    'Dating',
    0xFFE91E63
  ),
  ('olx|quikr', 'Classifieds', 0xFF00A5A8),
  (r'nobroker|magicbricks|99\s*acres|housing\.com', 'Property', 0xFFE53935),
  (r'swiggy\s*(genie|one)|zomato\s*gold', 'Membership', 0xFFFC8019),
  // Logistics and courier
  ('delhivery', 'Delhivery', 0xFFD32F2F),
  (
    r'blue\s*dart|dtdc|ecom\s*express|xpressbees|shadowfax|india\s*post|ekart',
    'Courier',
    0xFFE65100
  ),
  (r'porter\b|dunzo|borzo|shiprocket', 'Delivery', 0xFF1565C0),
  // Travel and hospitality
  (
    r'taj\s*(hotels|group)|\bihcl\b|oberoi|itc\s*hotels|marriott|hyatt|radisson|lemon\s*tree|treebo|fabhotels',
    'Hotel',
    0xFF8D6E63
  ),
  (r'thomas\s*cook|sotc|cox\s*and\s*kings|yatra', 'Travel agent', 0xFF1565C0),
  (
    r'akasa|go\s*first|alliance\s*air|air\s*asia|star\s*air',
    'Airline',
    0xFF1565C0
  ),
  (
    r'flixbus|abhibus|intrcity|zingbus|kallada|vrl\s*travels|srs\s*travels',
    'Bus',
    0xFFD32F2F
  ),
  (
    r'nammayatri|metro\s*rail|dmrc|bmrc|bmtc|kmrl|mmrcl',
    'Metro & bus',
    0xFF1565C0
  ),
  // Cinema and fun
  (r'inox|cinepolis|miraj|carnival\s*cinemas', 'Cinema', 0xFF6A1B9A),
  (
    r'wonderla|imagica|ramoji|essel\s*world|snow\s*world|fun\s*city',
    'Theme park',
    0xFFE65100
  ),
  // Government and insurance
  (
    r'hdfc\s*life|sbi\s*life|max\s*life|icici\s*pru|tata\s*aia|star\s*health|care\s*health|niva\s*bupa|new\s*india\s*assurance',
    'Insurer',
    0xFF1565C0
  ),
  (r'nps\s*trust|npscra|epfo|uidai', 'Government', 0xFF1565C0),
  (r'\bcbdt\b|\bgstn\b|\bnsdl\b|\butiitsl\b', 'Tax', 0xFF2E7D32),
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
