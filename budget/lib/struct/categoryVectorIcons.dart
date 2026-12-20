import 'package:budget/colors.dart';
import 'package:budget/core/theme/pro_lucide_icons.dart';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/struct/settings.dart';
import 'package:flutter/material.dart';

/// Storage prefix written into the existing `iconName` DB column for vector icons.
const String kVectorIconPrefix = "mi:";

class CategoryVectorIconGroup {
  const CategoryVectorIconGroup({
    required this.id,
    required this.labelKey,
    required this.icon,
  });

  final String id;
  final String labelKey;
  final IconData icon;
}

class CategoryVectorIcon {
  const CategoryVectorIcon({
    required this.id,
    required this.icon,
    required this.groupKey,
    required this.tags,
  });

  final String id;
  final IconData icon;
  final String groupKey;
  final List<String> tags;

  String get storageName => "$kVectorIconPrefix$id";
}

const List<CategoryVectorIconGroup> kCategoryVectorIconGroups = [
  CategoryVectorIconGroup(
    id: "food",
    labelKey: "icons.group-food",
    icon: Icons.restaurant_rounded,
  ),
  CategoryVectorIconGroup(
    id: "transport",
    labelKey: "icons.group-transport",
    icon: Icons.directions_car_rounded,
  ),
  CategoryVectorIconGroup(
    id: "housing",
    labelKey: "icons.group-housing",
    icon: Icons.home_rounded,
  ),
  CategoryVectorIconGroup(
    id: "shopping",
    labelKey: "icons.group-shopping",
    icon: Icons.shopping_bag_rounded,
  ),
  CategoryVectorIconGroup(
    id: "entertainment",
    labelKey: "icons.group-entertainment",
    icon: Icons.movie_rounded,
  ),
  CategoryVectorIconGroup(
    id: "health",
    labelKey: "icons.group-health",
    icon: Icons.favorite_rounded,
  ),
  CategoryVectorIconGroup(
    id: "education",
    labelKey: "icons.group-education",
    icon: Icons.school_rounded,
  ),
  CategoryVectorIconGroup(
    id: "finance",
    labelKey: "icons.group-finance",
    icon: Icons.account_balance_rounded,
  ),
  CategoryVectorIconGroup(
    id: "income",
    labelKey: "icons.group-income",
    icon: Icons.payments_rounded,
  ),
  CategoryVectorIconGroup(
    id: "loans",
    labelKey: "icons.group-loans",
    icon: Icons.handshake_rounded,
  ),
  CategoryVectorIconGroup(
    id: "family",
    labelKey: "icons.group-family",
    icon: Icons.family_restroom_rounded,
  ),
  CategoryVectorIconGroup(
    id: "travel",
    labelKey: "icons.group-travel",
    icon: Icons.flight_rounded,
  ),
  CategoryVectorIconGroup(
    id: "gifts",
    labelKey: "icons.group-gifts",
    icon: Icons.card_giftcard_rounded,
  ),
  CategoryVectorIconGroup(
    id: "work",
    labelKey: "icons.group-work",
    icon: Icons.work_rounded,
  ),
  CategoryVectorIconGroup(
    id: "other",
    labelKey: "icons.group-other",
    icon: Icons.category_rounded,
  ),
];

/// Curated set of standard Flutter 3.x Material Rounded icons (178 icons across 15 groups).
const List<CategoryVectorIcon> kCategoryVectorIcons = [
  // ===================== FOOD & DRINK =====================
  CategoryVectorIcon(
    id: "restaurant",
    icon: Icons.restaurant_rounded,
    groupKey: "icons.group-food",
    tags: ["ăn uống", "nhà hàng", "quán ăn", "cơm", "bữa ăn", "đồ ăn", "food", "dining", "restaurant", "meal"],
  ),
  CategoryVectorIcon(
    id: "local_cafe",
    icon: Icons.local_cafe_rounded,
    groupKey: "icons.group-food",
    tags: ["cà phê", "cafe", "trà sữa", "đồ uống", "nước uống", "coffee", "tea", "drink", "drinks"],
  ),
  CategoryVectorIcon(
    id: "coffee",
    icon: Icons.coffee_rounded,
    groupKey: "icons.group-food",
    tags: ["cà phê", "ly cà phê", "coffee", "espresso", "latte", "morning"],
  ),
  CategoryVectorIcon(
    id: "local_bar",
    icon: Icons.local_bar_rounded,
    groupKey: "icons.group-food",
    tags: ["bia", "rượu", "nhậu", "quán bar", "cocktail", "nước ngọt", "bar", "beer", "alcohol", "soda"],
  ),
  CategoryVectorIcon(
    id: "liquor",
    icon: Icons.liquor_rounded,
    groupKey: "icons.group-food",
    tags: ["rượu vang", "bia rượu", "tiệc", "wine", "liquor", "bottle"],
  ),
  CategoryVectorIcon(
    id: "fastfood",
    icon: Icons.fastfood_rounded,
    groupKey: "icons.group-food",
    tags: ["đồ ăn nhanh", "ăn vặt", "burger", "gà rán", "fastfood", "snack", "takeaway"],
  ),
  CategoryVectorIcon(
    id: "local_pizza",
    icon: Icons.local_pizza_rounded,
    groupKey: "icons.group-food",
    tags: ["pizza", "bánh pizza", "đồ ăn nhanh", "tiệc"],
  ),
  CategoryVectorIcon(
    id: "ramen_dining",
    icon: Icons.ramen_dining_rounded,
    groupKey: "icons.group-food",
    tags: ["phở", "bún", "mì", "hủ tiếu", "lẩu", "ramen", "noodle", "soup"],
  ),
  CategoryVectorIcon(
    id: "bakery_dining",
    icon: Icons.bakery_dining_rounded,
    groupKey: "icons.group-food",
    tags: ["bánh mì", "bánh ngọt", "tiệm bánh", "ăn sáng", "bakery", "bread", "croissant"],
  ),
  CategoryVectorIcon(
    id: "cake",
    icon: Icons.cake_rounded,
    groupKey: "icons.group-food",
    tags: ["bánh kem", "sinh nhật", "tráng miệng", "cake", "birthday", "dessert"],
  ),
  CategoryVectorIcon(
    id: "icecream",
    icon: Icons.icecream_rounded,
    groupKey: "icons.group-food",
    tags: ["kem", "tráng miệng", "ăn vặt", "trà sữa", "ice cream", "sweet", "dessert"],
  ),
  CategoryVectorIcon(
    id: "local_grocery_store",
    icon: Icons.local_grocery_store_rounded,
    groupKey: "icons.group-food",
    tags: ["đi chợ", "siêu thị", "tạp hóa", "thực phẩm", "rau củ", "groceries", "grocery", "supermarket", "market"],
  ),
  CategoryVectorIcon(
    id: "breakfast_dining",
    icon: Icons.breakfast_dining_rounded,
    groupKey: "icons.group-food",
    tags: ["ăn sáng", "bữa sáng", "breakfast", "brunch"],
  ),
  CategoryVectorIcon(
    id: "lunch_dining",
    icon: Icons.lunch_dining_rounded,
    groupKey: "icons.group-food",
    tags: ["ăn trua", "ăn trưa", "bữa trưa", "cơm văn phòng", "lunch", "burger"],
  ),
  CategoryVectorIcon(
    id: "dinner_dining",
    icon: Icons.dinner_dining_rounded,
    groupKey: "icons.group-food",
    tags: ["ăn tối", "bữa tối", "liên hoan", "tiệc tối", "dinner", "banquet"],
  ),

  // ===================== TRANSPORT =====================
  CategoryVectorIcon(
    id: "directions_car",
    icon: Icons.directions_car_rounded,
    groupKey: "icons.group-transport",
    tags: ["ô tô", "xe hơi", "di chuyển", "đi lại", "car", "auto", "driving", "transport"],
  ),
  CategoryVectorIcon(
    id: "two_wheeler",
    icon: Icons.two_wheeler_rounded,
    groupKey: "icons.group-transport",
    tags: ["xe máy", "mô tô", "grabbike", "motorbike", "motorcycle", "scooter"],
  ),
  CategoryVectorIcon(
    id: "directions_bus",
    icon: Icons.directions_bus_rounded,
    groupKey: "icons.group-transport",
    tags: ["xe buýt", "xe khách", "giao thông công cộng", "bus", "transit", "coach"],
  ),
  CategoryVectorIcon(
    id: "train",
    icon: Icons.train_rounded,
    groupKey: "icons.group-transport",
    tags: ["tàu hỏa", "xe lửa", "tàu điện", "train", "railway", "transit"],
  ),
  CategoryVectorIcon(
    id: "subway",
    icon: Icons.subway_rounded,
    groupKey: "icons.group-transport",
    tags: ["metro", "tàu điện ngầm", "subway", "transit"],
  ),
  CategoryVectorIcon(
    id: "local_taxi",
    icon: Icons.local_taxi_rounded,
    groupKey: "icons.group-transport",
    tags: ["taxi", "grab", "grabcar", "xanh sm", "be", "đặt xe", "cab", "ride"],
  ),
  CategoryVectorIcon(
    id: "local_gas_station",
    icon: Icons.local_gas_station_rounded,
    groupKey: "icons.group-transport",
    tags: ["xăng", "đổ xăng", "xăng xe", "nhiên liệu", "dầu", "gas", "fuel", "petrol"],
  ),
  CategoryVectorIcon(
    id: "ev_station",
    icon: Icons.ev_station_rounded,
    groupKey: "icons.group-transport",
    tags: ["sạc điện", "xe điện", "vinfast", "ev", "charging"],
  ),
  CategoryVectorIcon(
    id: "local_parking",
    icon: Icons.local_parking_rounded,
    groupKey: "icons.group-transport",
    tags: ["gửi xe", "đỗ xe", "bãi xe", "thu phí", "vetc", "epass", "parking", "toll"],
  ),
  CategoryVectorIcon(
    id: "pedal_bike",
    icon: Icons.pedal_bike_rounded,
    groupKey: "icons.group-transport",
    tags: ["xe đạp", "đạp xe", "bike", "bicycle", "cycling"],
  ),
  CategoryVectorIcon(
    id: "electric_scooter",
    icon: Icons.electric_scooter_rounded,
    groupKey: "icons.group-transport",
    tags: ["xe điện", "scooter", "xe đạp điện"],
  ),
  CategoryVectorIcon(
    id: "car_repair",
    icon: Icons.car_repair_rounded,
    groupKey: "icons.group-transport",
    tags: ["sửa xe", "bảo dưỡng", "thay nhớt", "bảo trì xe", "repair", "maintenance", "mechanic"],
  ),
  CategoryVectorIcon(
    id: "local_car_wash",
    icon: Icons.local_car_wash_rounded,
    groupKey: "icons.group-transport",
    tags: ["rửa xe", "chăm sóc xe", "car wash"],
  ),
  CategoryVectorIcon(
    id: "commute",
    icon: Icons.commute_rounded,
    groupKey: "icons.group-transport",
    tags: ["đi lại", "di chuyển", "công tác", "commute", "transport", "transportation"],
  ),

  // ===================== HOUSING & UTILITIES =====================
  CategoryVectorIcon(
    id: "home",
    icon: Icons.home_rounded,
    groupKey: "icons.group-housing",
    tags: ["nhà cửa", "tiền nhà", "thuê nhà", "gia đình", "home", "house", "housing", "rent"],
  ),
  CategoryVectorIcon(
    id: "apartment",
    icon: Icons.apartment_rounded,
    groupKey: "icons.group-housing",
    tags: ["chung cư", "phòng trọ", "căn hộ", "phí quản lý", "apartment", "condo", "rent"],
  ),
  CategoryVectorIcon(
    id: "bolt",
    icon: Icons.bolt_rounded,
    groupKey: "icons.group-housing",
    tags: ["tiền điện", "điện", "hóa đơn điện", "evn", "electricity", "power", "utility"],
  ),
  CategoryVectorIcon(
    id: "water_drop",
    icon: Icons.water_drop_rounded,
    groupKey: "icons.group-housing",
    tags: ["tiền nước", "nước", "hóa đơn nước", "water", "utility"],
  ),
  CategoryVectorIcon(
    id: "wifi",
    icon: Icons.wifi_rounded,
    groupKey: "icons.group-housing",
    tags: ["internet", "wifi", "mạng", "cước mạng", "fpt", "vnpt", "viettel"],
  ),
  CategoryVectorIcon(
    id: "phone_android",
    icon: Icons.phone_android_rounded,
    groupKey: "icons.group-housing",
    tags: ["điện thoại", "nạp tiền điện thoại", "4g", "5g", "cước di động", "phone", "mobile", "telecom"],
  ),
  CategoryVectorIcon(
    id: "receipt_long",
    icon: Icons.receipt_long_rounded,
    groupKey: "icons.group-housing",
    tags: ["hóa đơn", "phí", "tiện ích", "dịch vụ", "bills", "bill", "fees", "utilities", "invoice"],
  ),
  CategoryVectorIcon(
    id: "local_fire_department",
    icon: Icons.local_fire_department_rounded,
    groupKey: "icons.group-housing",
    tags: ["gas", "bình gas", "nhiệt", "heating", "fire"],
  ),
  CategoryVectorIcon(
    id: "cleaning_services",
    icon: Icons.cleaning_services_rounded,
    groupKey: "icons.group-housing",
    tags: ["dọn nhà", "giúp việc", "giặt ủi", "vệ sinh", "rác", "cleaning", "laundry", "maid"],
  ),
  CategoryVectorIcon(
    id: "weekend",
    icon: Icons.weekend_rounded,
    groupKey: "icons.group-housing",
    tags: ["nội thất", "sofa", "phòng khách", "trang trí nhà", "furniture", "living", "decor"],
  ),
  CategoryVectorIcon(
    id: "chair",
    icon: Icons.chair_rounded,
    groupKey: "icons.group-housing",
    tags: ["ghế", "bàn ghế", "nội thất", "chair", "furniture"],
  ),
  CategoryVectorIcon(
    id: "bed",
    icon: Icons.bed_rounded,
    groupKey: "icons.group-housing",
    tags: ["phòng ngủ", "giường", "chăn ga", "bed", "bedroom"],
  ),
  CategoryVectorIcon(
    id: "kitchen",
    icon: Icons.kitchen_rounded,
    groupKey: "icons.group-housing",
    tags: ["nhà bếp", "đồ gia dụng", "tủ lạnh", "thiết bị bếp", "kitchen", "appliance"],
  ),
  CategoryVectorIcon(
    id: "build",
    icon: Icons.build_rounded,
    groupKey: "icons.group-housing",
    tags: ["sửa chữa", "bảo trì", "dụng cụ", "repair", "tools", "maintenance", "diy"],
  ),

  // ===================== SHOPPING =====================
  CategoryVectorIcon(
    id: "shopping_bag",
    icon: Icons.shopping_bag_rounded,
    groupKey: "icons.group-shopping",
    tags: ["mua sắm", "shopee", "lazada", "tiki", "tiktok shop", "shopping", "retail", "bag"],
  ),
  CategoryVectorIcon(
    id: "shopping_cart",
    icon: Icons.shopping_cart_rounded,
    groupKey: "icons.group-shopping",
    tags: ["giỏ hàng", "mua đồ", "đặt hàng", "online", "cart", "ecommerce", "shopping"],
  ),
  CategoryVectorIcon(
    id: "storefront",
    icon: Icons.storefront_rounded,
    groupKey: "icons.group-shopping",
    tags: ["cửa hàng", "tiệm", "chợ", "shop", "store", "boutique"],
  ),
  CategoryVectorIcon(
    id: "checkroom",
    icon: Icons.checkroom_rounded,
    groupKey: "icons.group-shopping",
    tags: ["quần áo", "thời trang", "giày dép", "váy", "áo", "clothes", "clothing", "fashion", "apparel"],
  ),
  CategoryVectorIcon(
    id: "watch",
    icon: Icons.watch_rounded,
    groupKey: "icons.group-shopping",
    tags: ["đồng hồ", "phụ kiện", "watch", "accessories"],
  ),
  CategoryVectorIcon(
    id: "diamond",
    icon: Icons.diamond_rounded,
    groupKey: "icons.group-shopping",
    tags: ["trang sức", "vàng", "kim cương", "nhẫn", "jewelry", "diamond", "gold", "luxury"],
  ),
  CategoryVectorIcon(
    id: "local_mall",
    icon: Icons.local_mall_rounded,
    groupKey: "icons.group-shopping",
    tags: ["trung tâm thương mại", "mua sắm", "mall", "shopping"],
  ),
  CategoryVectorIcon(
    id: "local_offer",
    icon: Icons.local_offer_rounded,
    groupKey: "icons.group-shopping",
    tags: ["khuyến mãi", "giảm giá", "voucher", "mã giảm giá", "sale", "deal", "discount", "coupon"],
  ),
  CategoryVectorIcon(
    id: "redeem",
    icon: Icons.redeem_rounded,
    groupKey: "icons.group-shopping",
    tags: ["quà", "đổi thưởng", "thẻ quà tặng", "redeem", "reward", "voucher"],
  ),
  CategoryVectorIcon(
    id: "inventory_2",
    icon: Icons.inventory_2_rounded,
    groupKey: "icons.group-shopping",
    tags: ["gói hàng", "hộp", "đồ dùng", "kho", "package", "box", "supplies"],
  ),
  CategoryVectorIcon(
    id: "local_shipping",
    icon: Icons.local_shipping_rounded,
    groupKey: "icons.group-shopping",
    tags: ["giao hàng", "phí ship", "vận chuyển", "chuyển phát", "shipping", "delivery", "courier"],
  ),
  CategoryVectorIcon(
    id: "devices",
    icon: Icons.devices_rounded,
    groupKey: "icons.group-shopping",
    tags: ["điện tử", "đồ công nghệ", "thiết bị", "electronics", "gadgets", "devices"],
  ),

  // ===================== ENTERTAINMENT =====================
  CategoryVectorIcon(
    id: "movie",
    icon: Icons.movie_rounded,
    groupKey: "icons.group-entertainment",
    tags: ["xem phim", "rạp phim", "cgv", "vé phim", "netflix", "giải trí", "movie", "movies", "cinema", "entertainment"],
  ),
  CategoryVectorIcon(
    id: "music_note",
    icon: Icons.music_note_rounded,
    groupKey: "icons.group-entertainment",
    tags: ["âm nhạc", "nhạc", "spotify", "concert", "music", "audio", "song"],
  ),
  CategoryVectorIcon(
    id: "sports_esports",
    icon: Icons.sports_esports_rounded,
    groupKey: "icons.group-entertainment",
    tags: ["game", "chơi game", "nạp game", "steam", "ps5", "gaming", "esports", "video game"],
  ),
  CategoryVectorIcon(
    id: "theater_comedy",
    icon: Icons.theater_comedy_rounded,
    groupKey: "icons.group-entertainment",
    tags: ["kịch", "hài", "biểu diễn", "giải trí", "show", "theater", "comedy", "entertainment"],
  ),
  CategoryVectorIcon(
    id: "live_tv",
    icon: Icons.live_tv_rounded,
    groupKey: "icons.group-entertainment",
    tags: ["tivi", "truyền hình", "youtube", "streaming", "tv", "stream"],
  ),
  CategoryVectorIcon(
    id: "headphones",
    icon: Icons.headphones_rounded,
    groupKey: "icons.group-entertainment",
    tags: ["tai nghe", "podcast", "nhạc", "headphones", "audio"],
  ),
  CategoryVectorIcon(
    id: "camera_alt",
    icon: Icons.camera_alt_rounded,
    groupKey: "icons.group-entertainment",
    tags: ["chụp ảnh", "máy ảnh", "nhiếp ảnh", "camera", "photo", "photography"],
  ),
  CategoryVectorIcon(
    id: "celebration",
    icon: Icons.celebration_rounded,
    groupKey: "icons.group-entertainment",
    tags: ["tiệc tùng", "lễ hội", "sinh nhật", "ăn mừng", "party", "celebration", "event", "festival"],
  ),
  CategoryVectorIcon(
    id: "nightlife",
    icon: Icons.nightlife_rounded,
    groupKey: "icons.group-entertainment",
    tags: ["đi chơi tối", "club", "bar", "pub", "nightlife", "hangout"],
  ),
  CategoryVectorIcon(
    id: "casino",
    icon: Icons.casino_rounded,
    groupKey: "icons.group-entertainment",
    tags: ["board game", "xổ số", "vietlott", "trò chơi", "casino", "lottery", "dice"],
  ),
  CategoryVectorIcon(
    id: "mic",
    icon: Icons.mic_rounded,
    groupKey: "icons.group-entertainment",
    tags: ["karaoke", "hát", "thu âm", "mic", "singing"],
  ),
  CategoryVectorIcon(
    id: "palette",
    icon: Icons.palette_rounded,
    groupKey: "icons.group-entertainment",
    tags: ["nghệ thuật", "vẽ", "sở thích", "thủ công", "art", "hobby", "craft", "design"],
  ),
  CategoryVectorIcon(
    id: "local_activity",
    icon: Icons.local_activity_rounded,
    groupKey: "icons.group-entertainment",
    tags: ["vé", "sự kiện", "hoạt động", "vui chơi", "ticket", "activities", "event"],
  ),

  // ===================== HEALTH & FITNESS =====================
  CategoryVectorIcon(
    id: "favorite",
    icon: Icons.favorite_rounded,
    groupKey: "icons.group-health",
    tags: ["sức khỏe", "y tế", "hẹn hò", "người yêu", "health", "love", "care", "heart"],
  ),
  CategoryVectorIcon(
    id: "local_hospital",
    icon: Icons.local_hospital_rounded,
    groupKey: "icons.group-health",
    tags: ["bệnh viện", "khám bệnh", "bác sĩ", "phòng khám", "y tế", "hospital", "doctor", "clinic", "healthcare"],
  ),
  CategoryVectorIcon(
    id: "medical_services",
    icon: Icons.medical_services_rounded,
    groupKey: "icons.group-health",
    tags: ["y tế", "nha khoa", "chữa bệnh", "xét nghiệm", "medical", "dental", "dentist", "health"],
  ),
  CategoryVectorIcon(
    id: "medication",
    icon: Icons.medication_rounded,
    groupKey: "icons.group-health",
    tags: ["thuốc", "nhà thuốc", "tiền thuốc", "vitamin", "long châu", "pharmacity", "pharmacy", "medicine", "drug"],
  ),
  CategoryVectorIcon(
    id: "fitness_center",
    icon: Icons.fitness_center_rounded,
    groupKey: "icons.group-health",
    tags: ["gym", "tập gym", "thể hình", "thể thao", "fitness", "workout", "exercise"],
  ),
  CategoryVectorIcon(
    id: "spa",
    icon: Icons.spa_rounded,
    groupKey: "icons.group-health",
    tags: ["làm đẹp", "spa", "massage", "chăm sóc da", "skincare", "mỹ phẩm", "beauty", "wellness", "cosmetics"],
  ),
  CategoryVectorIcon(
    id: "self_improvement",
    icon: Icons.self_improvement_rounded,
    groupKey: "icons.group-health",
    tags: ["yoga", "thiền", "thư giãn", "chăm sóc bản thân", "yoga", "meditation", "mindfulness"],
  ),
  CategoryVectorIcon(
    id: "directions_run",
    icon: Icons.directions_run_rounded,
    groupKey: "icons.group-health",
    tags: ["chạy bộ", "thể dục", "marathon", "running", "jogging", "cardio"],
  ),
  CategoryVectorIcon(
    id: "pool",
    icon: Icons.pool_rounded,
    groupKey: "icons.group-health",
    tags: ["bơi lội", "hồ bơi", "swimming", "pool"],
  ),
  CategoryVectorIcon(
    id: "sports_soccer",
    icon: Icons.sports_soccer_rounded,
    groupKey: "icons.group-health",
    tags: ["bóng đá", "đá bóng", "thể thao", "sân bóng", "soccer", "football", "sports"],
  ),
  CategoryVectorIcon(
    id: "sports_tennis",
    icon: Icons.sports_tennis_rounded,
    groupKey: "icons.group-health",
    tags: ["cầu lông", "tennis", "pickleball", "thể thao", "badminton", "tennis", "sport"],
  ),
  CategoryVectorIcon(
    id: "content_cut",
    icon: Icons.content_cut_rounded,
    groupKey: "icons.group-health",
    tags: ["cắt tóc", "làm tóc", "gội đầu", "tiệm tóc", "haircut", "barber", "salon"],
  ),
  CategoryVectorIcon(
    id: "face_retouching_natural",
    icon: Icons.face_retouching_natural_rounded,
    groupKey: "icons.group-health",
    tags: ["mỹ phẩm", "trang điểm", "skincare", "làm đẹp", "makeup", "beauty", "touchups"],
  ),

  // ===================== EDUCATION =====================
  CategoryVectorIcon(
    id: "school",
    icon: Icons.school_rounded,
    groupKey: "icons.group-education",
    tags: ["học tập", "giáo dục", "học phí", "trường học", "khóa học", "education", "school", "tuition", "study", "course"],
  ),
  CategoryVectorIcon(
    id: "menu_book",
    icon: Icons.menu_book_rounded,
    groupKey: "icons.group-education",
    tags: ["sách", "nhà sách", "tài liệu", "đọc sách", "book", "books", "reading"],
  ),
  CategoryVectorIcon(
    id: "auto_stories",
    icon: Icons.auto_stories_rounded,
    groupKey: "icons.group-education",
    tags: ["truyện", "ebook", "tạp chí", "học", "stories", "journal", "textbook"],
  ),
  CategoryVectorIcon(
    id: "edit_note",
    icon: Icons.edit_note_rounded,
    groupKey: "icons.group-education",
    tags: ["văn phòng phẩm", "vở", "bút", "ghi chép", "stationery", "notebook", "notes"],
  ),
  CategoryVectorIcon(
    id: "science",
    icon: Icons.science_rounded,
    groupKey: "icons.group-education",
    tags: ["khoa học", "thí nghiệm", "nghiên cứu", "science", "research", "lab"],
  ),
  CategoryVectorIcon(
    id: "translate",
    icon: Icons.translate_rounded,
    groupKey: "icons.group-education",
    tags: ["tiếng anh", "ngoại ngữ", "ielts", "toeic", "language", "english", "translate"],
  ),
  CategoryVectorIcon(
    id: "calculate",
    icon: Icons.calculate_rounded,
    groupKey: "icons.group-education",
    tags: ["toán", "kế toán", "thuế", "tính toán", "accounting", "tax", "math"],
  ),
  CategoryVectorIcon(
    id: "psychology",
    icon: Icons.psychology_rounded,
    groupKey: "icons.group-education",
    tags: ["kỹ năng", "tư vấn", "tâm lý", "coaching", "mentor", "therapy", "learning"],
  ),
  CategoryVectorIcon(
    id: "library_books",
    icon: Icons.library_books_rounded,
    groupKey: "icons.group-education",
    tags: ["thư viện", "khóa học online", "udemy", "coursera", "library", "courses"],
  ),

  // ===================== FINANCE & BANKING =====================
  CategoryVectorIcon(
    id: "account_balance",
    icon: Icons.account_balance_rounded,
    groupKey: "icons.group-finance",
    tags: ["ngân hàng", "thuế", "phí ngân hàng", "tài chính", "bank", "banking", "tax", "finance"],
  ),
  CategoryVectorIcon(
    id: "account_balance_wallet",
    icon: Icons.account_balance_wallet_rounded,
    groupKey: "icons.group-finance",
    tags: ["ví", "tiền mặt", "số dư", "wallet", "cash", "budget"],
  ),
  CategoryVectorIcon(
    id: "credit_card",
    icon: Icons.credit_card_rounded,
    groupKey: "icons.group-finance",
    tags: ["thẻ tín dụng", "thẻ ngân hàng", "trả góp", "credit card", "card", "installment"],
  ),
  CategoryVectorIcon(
    id: "savings",
    icon: Icons.savings_rounded,
    groupKey: "icons.group-finance",
    tags: ["tiết kiệm", "heo đất", "quỹ dự phòng", "mục tiêu", "tích lũy", "savings", "saving", "piggy bank", "goal", "fund"],
  ),
  CategoryVectorIcon(
    id: "trending_up",
    icon: Icons.trending_up_rounded,
    groupKey: "icons.group-finance",
    tags: ["đầu tư", "chứng khoán", "cổ phiếu", "cổ tức", "lợi nhuận", "invest", "investment", "stock", "stocks", "profit"],
  ),
  CategoryVectorIcon(
    id: "show_chart",
    icon: Icons.show_chart_rounded,
    groupKey: "icons.group-finance",
    tags: ["biểu đồ", "quỹ mở", "etf", "giao dịch", "chart", "trading", "market"],
  ),
  CategoryVectorIcon(
    id: "pie_chart",
    icon: Icons.pie_chart_rounded,
    groupKey: "icons.group-finance",
    tags: ["danh mục đầu tư", "phân bổ", "ngân sách", "portfolio", "analytics"],
  ),
  CategoryVectorIcon(
    id: "swap_horiz",
    icon: Icons.swap_horiz_rounded,
    groupKey: "icons.group-finance",
    tags: ["chuyển khoản", "chuyển tiền", "cân bằng số dư", "điều chỉnh số dư", "transfer", "balance", "correction"],
  ),
  CategoryVectorIcon(
    id: "balance",
    icon: Icons.balance_rounded,
    groupKey: "icons.group-finance",
    tags: ["cân bằng", "điều chỉnh", "số dư", "pháp lý", "balance", "adjustment", "legal"],
  ),
  CategoryVectorIcon(
    id: "currency_exchange",
    icon: Icons.currency_exchange_rounded,
    groupKey: "icons.group-finance",
    tags: ["đổi tiền", "ngoại tệ", "tỷ giá", "forex", "exchange", "currency"],
  ),
  CategoryVectorIcon(
    id: "currency_bitcoin",
    icon: Icons.currency_bitcoin_rounded,
    groupKey: "icons.group-finance",
    tags: ["crypto", "bitcoin", "tiền điện tử", "coin", "usdt", "blockchain"],
  ),
  CategoryVectorIcon(
    id: "shield",
    icon: Icons.shield_rounded,
    groupKey: "icons.group-finance",
    tags: ["bảo hiểm", "bảo vệ", "an toàn", "insurance", "protection", "security"],
  ),
  CategoryVectorIcon(
    id: "verified_user",
    icon: Icons.verified_user_rounded,
    groupKey: "icons.group-finance",
    tags: ["bảo hiểm nhân thọ", "bảo hiểm y tế", "bảo lãnh", "insurance", "warranty"],
  ),
  CategoryVectorIcon(
    id: "percent",
    icon: Icons.percent_rounded,
    groupKey: "icons.group-finance",
    tags: ["lãi suất", "tiền lãi", "thuế", "hoa hồng", "interest", "rate", "commission", "tax"],
  ),

  // ===================== INCOME & SALARY =====================
  CategoryVectorIcon(
    id: "payments",
    icon: Icons.payments_rounded,
    groupKey: "icons.group-income",
    tags: ["thu nhập", "lương", "tiền lương", "nhận tiền", "thanh toán", "income", "salary", "paycheck", "wage"],
  ),
  CategoryVectorIcon(
    id: "attach_money",
    icon: Icons.attach_money_rounded,
    groupKey: "icons.group-income",
    tags: ["tiền", "thu nhập khác", "money", "cash", "income", "dollar"],
  ),
  CategoryVectorIcon(
    id: "paid",
    icon: Icons.paid_rounded,
    groupKey: "icons.group-income",
    tags: ["tiền xu", "thu nhập", "hoàn tiền", "cashback", "coin", "refund", "paid"],
  ),
  CategoryVectorIcon(
    id: "monetization_on",
    icon: Icons.monetization_on_rounded,
    groupKey: "icons.group-income",
    tags: ["kiếm tiền", "doanh thu", "lợi nhuận", "revenue", "earnings", "monetization"],
  ),
  CategoryVectorIcon(
    id: "price_check",
    icon: Icons.price_check_rounded,
    groupKey: "icons.group-income",
    tags: ["hoàn tiền", "thanh toán", "duyệt chi", "refund", "reimbursement", "cashback"],
  ),
  CategoryVectorIcon(
    id: "point_of_sale",
    icon: Icons.point_of_sale_rounded,
    groupKey: "icons.group-income",
    tags: ["bán hàng", "kinh doanh", "doanh thu", "sales", "pos", "merchant"],
  ),
  CategoryVectorIcon(
    id: "store",
    icon: Icons.store_rounded,
    groupKey: "icons.group-income",
    tags: ["kinh doanh", "cửa hàng", "thu nhập kinh doanh", "business", "shop"],
  ),
  CategoryVectorIcon(
    id: "emoji_events",
    icon: Icons.emoji_events_rounded,
    groupKey: "icons.group-income",
    tags: ["thưởng", "tiền thưởng", "giải thưởng", "học bổng", "bonus", "award", "prize", "scholarship"],
  ),
  CategoryVectorIcon(
    id: "workspace_premium",
    icon: Icons.workspace_premium_rounded,
    groupKey: "icons.group-income",
    tags: ["thưởng", "thành tích", "vip", "bonus", "premium", "reward"],
  ),
  CategoryVectorIcon(
    id: "sell",
    icon: Icons.sell_rounded,
    groupKey: "icons.group-income",
    tags: ["bán đồ cũ", "thanh lý", "bán hàng", "sell", "resale", "tag"],
  ),

  // ===================== LOANS & DEBT =====================
  CategoryVectorIcon(
    id: "handshake",
    icon: Icons.handshake_rounded,
    groupKey: "icons.group-loans",
    tags: ["vay nợ", "cho vay", "nợ", "mượn tiền", "trả nợ", "thu hồi nợ", "loan", "loans", "debt", "borrow", "lend", "credit"],
  ),
  CategoryVectorIcon(
    id: "request_quote",
    icon: Icons.request_quote_rounded,
    groupKey: "icons.group-loans",
    tags: ["đòi nợ", "nhắc nợ", "hóa đơn nợ", "báo giá", "quote", "invoice", "debt"],
  ),
  CategoryVectorIcon(
    id: "credit_score",
    icon: Icons.credit_score_rounded,
    groupKey: "icons.group-loans",
    tags: ["tín dụng", "trả nợ", "đã thanh toán", "credit", "repayment", "settled"],
  ),
  CategoryVectorIcon(
    id: "receipt",
    icon: Icons.receipt_rounded,
    groupKey: "icons.group-loans",
    tags: ["biên lai", "giấy nợ", "chứng từ", "receipt", "voucher", "record"],
  ),
  CategoryVectorIcon(
    id: "real_estate_agent",
    icon: Icons.real_estate_agent_rounded,
    groupKey: "icons.group-loans",
    tags: ["vay mua nhà", "trả góp nhà", "bất động sản", "mortgage", "real estate", "property"],
  ),
  CategoryVectorIcon(
    id: "gavel",
    icon: Icons.gavel_rounded,
    groupKey: "icons.group-loans",
    tags: ["tiền phạt", "vi phạm", "pháp lý", "hợp đồng", "fine", "penalty", "legal"],
  ),
  CategoryVectorIcon(
    id: "schedule",
    icon: Icons.schedule_rounded,
    groupKey: "icons.group-loans",
    tags: ["đến hạn", "kỳ hạn", "trả chậm", "due", "deadline", "schedule"],
  ),
  CategoryVectorIcon(
    id: "event_repeat",
    icon: Icons.event_repeat_rounded,
    groupKey: "icons.group-loans",
    tags: ["trả góp", "định kỳ", "lặp lại", "recurring", "installment", "monthly"],
  ),
  CategoryVectorIcon(
    id: "sync_alt",
    icon: Icons.sync_alt_rounded,
    groupKey: "icons.group-loans",
    tags: ["vay mượn", "ứng tiền", "hoàn ứng", "advance", "settle"],
  ),

  // ===================== FAMILY & PETS =====================
  CategoryVectorIcon(
    id: "family_restroom",
    icon: Icons.family_restroom_rounded,
    groupKey: "icons.group-family",
    tags: ["gia đình", "bố mẹ", "biếu bố mẹ", "phụ cấp gia đình", "family", "parents", "household"],
  ),
  CategoryVectorIcon(
    id: "child_care",
    icon: Icons.child_care_rounded,
    groupKey: "icons.group-family",
    tags: ["con cái", "em bé", "tã sữa", "trẻ em", "baby", "kids", "children", "childcare"],
  ),
  CategoryVectorIcon(
    id: "child_friendly",
    icon: Icons.child_friendly_rounded,
    groupKey: "icons.group-family",
    tags: ["xe đẩy", "trẻ nhỏ", "đồ cho bé", "stroller", "baby"],
  ),
  CategoryVectorIcon(
    id: "stroller",
    icon: Icons.stroller_rounded,
    groupKey: "icons.group-family",
    tags: ["mẹ và bé", "chăm bé", "baby", "infant"],
  ),
  CategoryVectorIcon(
    id: "pets",
    icon: Icons.pets_rounded,
    groupKey: "icons.group-family",
    tags: ["thú cưng", "chó", "mèo", "cát mèo", "thú y", "pet", "pets", "dog", "cat", "vet"],
  ),
  CategoryVectorIcon(
    id: "elderly",
    icon: Icons.elderly_rounded,
    groupKey: "icons.group-family",
    tags: ["ông bà", "cha mẹ", "người lớn tuổi", "phụng dưỡng", "elderly", "parents"],
  ),
  CategoryVectorIcon(
    id: "groups",
    icon: Icons.groups_rounded,
    groupKey: "icons.group-family",
    tags: ["nhóm", "bạn bè", "quỹ nhóm", "câu lạc bộ", "group", "friends", "club", "team"],
  ),
  CategoryVectorIcon(
    id: "people",
    icon: Icons.people_rounded,
    groupKey: "icons.group-family",
    tags: ["bạn bè", "xã giao", "gặp gỡ", "chia tiền", "people", "friends", "social"],
  ),
  CategoryVectorIcon(
    id: "person",
    icon: Icons.person_rounded,
    groupKey: "icons.group-family",
    tags: ["cá nhân", "chi tiêu cá nhân", "bản thân", "personal", "self"],
  ),
  CategoryVectorIcon(
    id: "toys",
    icon: Icons.toys_rounded,
    groupKey: "icons.group-family",
    tags: ["đồ chơi", "trẻ em", "mô hình", "toys", "figure", "kids"],
  ),

  // ===================== TRAVEL =====================
  CategoryVectorIcon(
    id: "flight",
    icon: Icons.flight_rounded,
    groupKey: "icons.group-travel",
    tags: ["du lịch", "máy bay", "vé máy bay", "chuyến bay", "travel", "flight", "airplane", "vacation"],
  ),
  CategoryVectorIcon(
    id: "hotel",
    icon: Icons.hotel_rounded,
    groupKey: "icons.group-travel",
    tags: ["khách sạn", "homestay", "resort", "lưu trú", "hotel", "stay", "accommodation"],
  ),
  CategoryVectorIcon(
    id: "luggage",
    icon: Icons.luggage_rounded,
    groupKey: "icons.group-travel",
    tags: ["hành lý", "vali", "chuyến đi", "công tác", "luggage", "trip", "suitcase"],
  ),
  CategoryVectorIcon(
    id: "beach_access",
    icon: Icons.beach_access_rounded,
    groupKey: "icons.group-travel",
    tags: ["biển", "nghỉ dưỡng", "kỳ nghỉ", "beach", "resort", "holiday", "summer"],
  ),
  CategoryVectorIcon(
    id: "landscape",
    icon: Icons.landscape_rounded,
    groupKey: "icons.group-travel",
    tags: ["cắm trại", "leo núi", "dã ngoại", "thiên nhiên", "camping", "nature", "mountain", "outdoor"],
  ),
  CategoryVectorIcon(
    id: "explore",
    icon: Icons.explore_rounded,
    groupKey: "icons.group-travel",
    tags: ["khám phá", "phượt", "du lịch", "explore", "adventure", "compass"],
  ),
  CategoryVectorIcon(
    id: "map",
    icon: Icons.map_rounded,
    groupKey: "icons.group-travel",
    tags: ["bản đồ", "tour", "lịch trình", "map", "tour", "guide"],
  ),
  CategoryVectorIcon(
    id: "directions_boat",
    icon: Icons.directions_boat_rounded,
    groupKey: "icons.group-travel",
    tags: ["tàu thủy", "du thuyền", "phà", "boat", "ferry", "cruise"],
  ),
  CategoryVectorIcon(
    id: "hiking",
    icon: Icons.hiking_rounded,
    groupKey: "icons.group-travel",
    tags: ["trekking", "leo núi", "đi bộ", "hiking", "trail"],
  ),
  CategoryVectorIcon(
    id: "attractions",
    icon: Icons.attractions_rounded,
    groupKey: "icons.group-travel",
    tags: ["công viên", "khu vui chơi", "tham quan", "theme park", "attractions", "sightseeing"],
  ),
  CategoryVectorIcon(
    id: "public",
    icon: Icons.public_rounded,
    groupKey: "icons.group-travel",
    tags: ["quốc tế", "nước ngoài", "visa", "hộ chiếu", "international", "global", "abroad"],
  ),

  // ===================== GIFTS & CHARITY =====================
  CategoryVectorIcon(
    id: "card_giftcard",
    icon: Icons.card_giftcard_rounded,
    groupKey: "icons.group-gifts",
    tags: ["quà tặng", "tặng quà", "hiếu hỉ", "đám cưới", "mừng cưới", "lì xì", "mừng tuổi", "gift", "gifts", "wedding", "present"],
  ),
  CategoryVectorIcon(
    id: "volunteer_activism",
    icon: Icons.volunteer_activism_rounded,
    groupKey: "icons.group-gifts",
    tags: ["từ thiện", "quyên góp", "ủng hộ", "cộng đồng", "charity", "donation", "donate", "volunteer"],
  ),
  CategoryVectorIcon(
    id: "local_florist",
    icon: Icons.local_florist_rounded,
    groupKey: "icons.group-gifts",
    tags: ["hoa", "hoa tươi", "cây cảnh", "làm vườn", "flower", "flowers", "plant", "garden"],
  ),
  CategoryVectorIcon(
    id: "favorite_border",
    icon: Icons.favorite_border_rounded,
    groupKey: "icons.group-gifts",
    tags: ["kỷ niệm", "tình cảm", "đám giỗ", "hiếu hỉ", "anniversary", "memorial"],
  ),
  CategoryVectorIcon(
    id: "church",
    icon: Icons.church_rounded,
    groupKey: "icons.group-gifts",
    tags: ["nhà thờ", "tôn giáo", "lễ", "church", "religion", "offering"],
  ),
  CategoryVectorIcon(
    id: "temple_buddhist",
    icon: Icons.temple_buddhist_rounded,
    groupKey: "icons.group-gifts",
    tags: ["đi chùa", "công đức", "cúng dường", "tâm linh", "temple", "pagoda"],
  ),
  CategoryVectorIcon(
    id: "loyalty",
    icon: Icons.loyalty_rounded,
    groupKey: "icons.group-gifts",
    tags: ["thành viên", "hội viên", "tích điểm", "tri ân", "membership", "loyalty"],
  ),
  CategoryVectorIcon(
    id: "stars",
    icon: Icons.stars_rounded,
    groupKey: "icons.group-gifts",
    tags: ["đặc biệt", "ưu tiên", "mừng lễ", "special", "milestone"],
  ),

  // ===================== WORK & TECH =====================
  CategoryVectorIcon(
    id: "work",
    icon: Icons.work_rounded,
    groupKey: "icons.group-work",
    tags: ["công việc", "văn phòng", "kinh doanh", "freelance", "work", "job", "office", "career"],
  ),
  CategoryVectorIcon(
    id: "business_center",
    icon: Icons.business_center_rounded,
    groupKey: "icons.group-work",
    tags: ["doanh nghiệp", "công ty", "đối tác", "tiếp khách", "business", "corporate", "client"],
  ),
  CategoryVectorIcon(
    id: "laptop",
    icon: Icons.laptop_rounded,
    groupKey: "icons.group-work",
    tags: ["laptop", "máy tính xách tay", "công nghệ", "làm việc", "tech", "macbook"],
  ),
  CategoryVectorIcon(
    id: "computer",
    icon: Icons.computer_rounded,
    groupKey: "icons.group-work",
    tags: ["máy tính", "pc", "màn hình", "phần mềm", "computer", "desktop", "software"],
  ),
  CategoryVectorIcon(
    id: "smartphone",
    icon: Icons.smartphone_rounded,
    groupKey: "icons.group-work",
    tags: ["điện thoại", "iphone", "ứng dụng", "app", "smartphone", "mobile"],
  ),
  CategoryVectorIcon(
    id: "cloud",
    icon: Icons.cloud_rounded,
    groupKey: "icons.group-work",
    tags: ["icloud", "google one", "lưu trữ đám mây", "hosting", "server", "cloud", "storage", "saas"],
  ),
  CategoryVectorIcon(
    id: "code",
    icon: Icons.code_rounded,
    groupKey: "icons.group-work",
    tags: ["lập trình", "phần mềm", "ai", "chatgpt", "domain", "code", "dev", "developer", "api"],
  ),
  CategoryVectorIcon(
    id: "print",
    icon: Icons.print_rounded,
    groupKey: "icons.group-work",
    tags: ["in ấn", "photocopy", "tài liệu", "giấy tờ", "print", "printing", "documents"],
  ),
  CategoryVectorIcon(
    id: "mail",
    icon: Icons.mail_rounded,
    groupKey: "icons.group-work",
    tags: ["bưu điện", "thư từ", "email", "mail", "post"],
  ),
  CategoryVectorIcon(
    id: "headset_mic",
    icon: Icons.headset_mic_rounded,
    groupKey: "icons.group-work",
    tags: ["hỗ trợ", "dịch vụ", "chăm sóc khách hàng", "support", "service"],
  ),
  CategoryVectorIcon(
    id: "memory",
    icon: Icons.memory_rounded,
    groupKey: "icons.group-work",
    tags: ["linh kiện", "phần cứng", "chip", "hardware", "electronics"],
  ),
  CategoryVectorIcon(
    id: "subscriptions",
    icon: Icons.subscriptions_rounded,
    groupKey: "icons.group-work",
    tags: ["đăng ký gói", "gói dịch vụ", "thuê bao", "subscription", "subscriptions", "plan"],
  ),

  // ===================== OTHER =====================
  CategoryVectorIcon(
    id: "category",
    icon: Icons.category_rounded,
    groupKey: "icons.group-other",
    tags: ["khác", "chi tiêu khác", "danh mục", "chung", "other", "misc", "category", "general"],
  ),
  CategoryVectorIcon(
    id: "star",
    icon: Icons.star_rounded,
    groupKey: "icons.group-other",
    tags: ["yêu thích", "quan trọng", "mục tiêu", "star", "favorite", "highlight"],
  ),
  CategoryVectorIcon(
    id: "flag",
    icon: Icons.flag_rounded,
    groupKey: "icons.group-other",
    tags: ["mục tiêu", "kế hoạch", "cột mốc", "goal", "target", "milestone", "flag"],
  ),
  CategoryVectorIcon(
    id: "bookmark",
    icon: Icons.bookmark_rounded,
    groupKey: "icons.group-other",
    tags: ["đánh dấu", "lưu", "bookmark", "saved"],
  ),
  CategoryVectorIcon(
    id: "label",
    icon: Icons.label_rounded,
    groupKey: "icons.group-other",
    tags: ["nhãn", "thẻ", "phân loại", "label", "tag"],
  ),
  CategoryVectorIcon(
    id: "lightbulb",
    icon: Icons.lightbulb_rounded,
    groupKey: "icons.group-other",
    tags: ["ý tưởng", "dự án", "sáng tạo", "idea", "project", "tip"],
  ),
  CategoryVectorIcon(
    id: "auto_awesome",
    icon: Icons.auto_awesome_rounded,
    groupKey: "icons.group-other",
    tags: ["tự động", "ai", "đặc biệt", "làm đẹp", "sparkle", "magic", "ai"],
  ),
  CategoryVectorIcon(
    id: "lock",
    icon: Icons.lock_rounded,
    groupKey: "icons.group-other",
    tags: ["bảo mật", "riêng tư", "khóa", "quỹ kín", "lock", "private", "security"],
  ),
  CategoryVectorIcon(
    id: "key",
    icon: Icons.key_rounded,
    groupKey: "icons.group-other",
    tags: ["chìa khóa", "thuê", "mở khóa", "key", "access"],
  ),
  CategoryVectorIcon(
    id: "eco",
    icon: Icons.eco_rounded,
    groupKey: "icons.group-other",
    tags: ["môi trường", "xanh", "cây cối", "hữu cơ", "eco", "green", "organic", "nature"],
  ),
  CategoryVectorIcon(
    id: "construction",
    icon: Icons.construction_rounded,
    groupKey: "icons.group-other",
    tags: ["xây dựng", "sửa nhà", "cải tạo", "construction", "renovation"],
  ),
  CategoryVectorIcon(
    id: "more_horiz",
    icon: Icons.more_horiz_rounded,
    groupKey: "icons.group-other",
    tags: ["khác", "linh tinh", "lặt vặt", "other", "misc", "more"],
  ),
  CategoryVectorIcon(
    id: "help_outline",
    icon: Icons.help_outline_rounded,
    groupKey: "icons.group-other",
    tags: ["chưa phân loại", "khác", "không rõ", "uncategorized", "unknown", "help"],
  ),
  CategoryVectorIcon(
    id: "push_pin",
    icon: Icons.push_pin_rounded,
    groupKey: "icons.group-other",
    tags: ["ghim", "cố định", "quan trọng", "pin", "fixed"],
  ),
];

final Map<String, CategoryVectorIcon> _vectorIconMap = {
  for (final item in kCategoryVectorIcons) item.id: item,
};

/// Strips Vietnamese diacritics (including đ/Đ -> d) and normalizes to lowercase.
String normalizeVietnameseText(String input) {
  const String src =
      'àáạảãâầấậẩẫăằắặẳẵèéẹẻẽêềếệểễìíịỉĩòóọỏõôồốộổỗơờớợởỡùúụủũưừứựửữỳýỵỷỹđ'
      'ÀÁẠẢÃÂẦẤẬẨẪĂẰẮẶẲẴÈÉẸẺẼÊỀẾỆỂỄÌÍỊỈĨÒÓỌỎÕÔỒỐỘỔỖƠỜỚỢỞỠÙÚỤỦŨƯỪỨỰỬỮỲÝỴỶỸĐ';
  const String dst =
      'aaaaaaaaaaaaaaaaaeeeeeeeeeeeiiiiiooooooooooooooooouuuuuuuuuuuyyyyyd'
      'aaaaaaaaaaaaaaaaaeeeeeeeeeeeiiiiiooooooooooooooooouuuuuuuuuuuyyyyyd';
  final StringBuffer buf = StringBuffer();
  for (int i = 0; i < input.length; i++) {
    final String ch = input[i];
    final int idx = src.indexOf(ch);
    if (idx != -1) {
      buf.write(dst[idx]);
    } else {
      buf.write(ch.toLowerCase());
    }
  }
  return buf
      .toString()
      .replaceAll(RegExp(r'[\u0300-\u036f]'), '')
      .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

/// Returns true when [iconName] uses the vector icon storage prefix (`"mi:"`).
bool isVectorIconName(String? iconName) {
  if (iconName == null) return false;
  final String cleaned = iconName.trim();
  return cleaned.startsWith(kVectorIconPrefix) &&
      cleaned.length > kVectorIconPrefix.length;
}

/// Returns true when [iconName] is empty, null, or a placeholder asset name.
bool isPlaceholderOrEmptyIcon(String? iconName) {
  if (iconName == null) return true;
  final String cleaned = iconName
      .trim()
      .replaceFirst("assets/categories/", "")
      .toLowerCase();
  return cleaned.isEmpty ||
      cleaned == "null" ||
      cleaned == "image.png" ||
      cleaned == "placeholder.png" ||
      cleaned == "none";
}

/// Resolves a stored `"mi:<id>"` string to its [IconData], or null if not found.
IconData? vectorIconFor(String? iconName) {
  if (!isVectorIconName(iconName)) return null;
  final String id = iconName!.trim().substring(kVectorIconPrefix.length);
  return _vectorIconMap[id]?.icon;
}

/// Returns true if [item] matches the accent-insensitive [rawQuery].
bool matchesVectorIconSearch(CategoryVectorIcon item, String rawQuery) {
  final String q = normalizeVietnameseText(rawQuery);
  if (q.isEmpty) return true;
  final List<String> tokens = q.split(' ').where((t) => t.isNotEmpty).toList();
  if (tokens.isEmpty) return true;

  final String normalizedId = item.id.replaceAll('_', ' ');
  final List<String> normalizedTags =
      item.tags.map(normalizeVietnameseText).toList();

  for (final String token in tokens) {
    final bool matched = normalizedId.contains(token) ||
        normalizedTags.any((tag) => tag.contains(token));
    if (!matched) return false;
  }
  return true;
}

/// Priority keyword -> vector icon ID rules for accurate VI/EN auto-suggestion.
const List<MapEntry<List<String>, String>> _prioritySuggestionRules = [
  // Balance & Transfers
  MapEntry(["can bang", "dieu chinh so du", "so du", "balance correction", "balance"], "balance"),
  MapEntry(["chuyen khoan", "chuyen tien", "transfer"], "swap_horiz"),

  // Loans & Debt
  MapEntry(["vay mua nha", "tra gop nha", "mortgage"], "real_estate_agent"),
  MapEntry(["tra gop", "installment"], "event_repeat"),
  MapEntry(["cho vay", "vay no", "muon tien", "tra no", "thu hoi no", "dang no", "cho no", "loan", "debt", "borrow", "lend"], "handshake"),

  // Savings & Goals
  MapEntry(["tiet kiem", "heo dat", "quy du phong", "tich luy", "muc tieu", "saving", "savings", "piggy", "goal", "emergency fund"], "savings"),

  // Investments & Crypto
  MapEntry(["crypto", "bitcoin", "usdt", "tien dien tu"], "currency_bitcoin"),
  MapEntry(["dau tu", "chung khoan", "co phieu", "co tuc", "quy mo", "invest", "stock", "etf"], "trending_up"),
  MapEntry(["ngoai te", "doi tien", "forex"], "currency_exchange"),

  // Income & Salary
  MapEntry(["thuong", "tien thuong", "hoc bong", "bonus", "prize", "award", "scholarship"], "emoji_events"),
  MapEntry(["hoan tien", "cashback", "refund", "reimbursement"], "price_check"),
  MapEntry(["ban hang", "doanh thu", "kinh doanh", "sales", "revenue"], "point_of_sale"),
  MapEntry(["tien lai", "lai suat", "hoa hong", "interest", "commission"], "percent"),
  MapEntry(["luong", "tien luong", "thu nhap", "salary", "payroll", "income", "wage"], "payments"),

  // Food & Drink (specific before general)
  MapEntry(["ca phe", "cafe", "coffee", "tra sua", "nuoc uong", "do uong", "drink", "tea"], "local_cafe"),
  MapEntry(["bia", "ruou", "nhau", "bar", "pub", "cocktail", "soda"], "local_bar"),
  MapEntry(["pho", "bun", "hu tieu", "lau", "ramen", "noodle"], "ramen_dining"),
  MapEntry(["banh mi", "banh ngot", "bakery", "bread"], "bakery_dining"),
  MapEntry(["pizza"], "local_pizza"),
  MapEntry(["kem", "ice cream", "trang mieng"], "icecream"),
  MapEntry(["an vat", "do an nhanh", "fastfood", "snack", "burger"], "fastfood"),
  MapEntry(["di cho", "sieu thi", "tap hoa", "thuc pham", "rau cu", "grocer", "supermarket", "market"], "local_grocery_store"),
  MapEntry(["an uong", "nha hang", "quan an", "an sang", "an trua", "an toi", "com", "do an", "bua an", "food", "dining", "restaurant", "meal"], "restaurant"),

  // Transport
  MapEntry(["do xang", "xang xe", "tien xang", "xang dau", "xang", "fuel", "gas", "petrol"], "local_gas_station"),
  MapEntry(["gui xe", "do xe", "bai xe", "vetc", "epass", "thu phi", "parking", "toll"], "local_parking"),
  MapEntry(["sua xe", "bao duong", "thay nhot", "car repair", "maintenance"], "car_repair"),
  MapEntry(["rua xe", "car wash"], "local_car_wash"),
  MapEntry(["taxi", "grab", "xanh sm", "dat xe"], "local_taxi"),
  MapEntry(["xe may", "mo to", "motorbike", "motorcycle"], "two_wheeler"),
  MapEntry(["xe buyt", "xe khach", "bus"], "directions_bus"),
  MapEntry(["tau hoa", "xe lua", "tau dien", "metro", "train", "subway"], "train"),
  MapEntry(["xe dap", "bike", "bicycle"], "pedal_bike"),
  MapEntry(["di chuyen", "di lai", "o to", "xe hoi", "transit", "transport", "car", "commute"], "directions_car"),

  // Housing & Utilities
  MapEntry(["tien dien", "hoa don dien", "dien luc", "evn", "electricity"], "bolt"),
  MapEntry(["tien nuoc", "cap nuoc", "hoa don nuoc", "water"], "water_drop"),
  MapEntry(["internet", "wifi", "cuoc mang", "mang"], "wifi"),
  MapEntry(["nap dien thoai", "cuoc dien thoai", "dien thoai", "4g", "5g", "telecom", "phone"], "phone_android"),
  MapEntry(["phong tro", "chung cu", "can ho", "phi quan ly", "apartment", "condo"], "apartment"),
  MapEntry(["tien nha", "thue nha", "nha cua", "rent", "housing", "house", "home"], "home"),
  MapEntry(["don nha", "giup viec", "giat ui", "ve sinh", "cleaning", "laundry"], "cleaning_services"),
  MapEntry(["noi that", "trang tri nha", "furniture", "decor"], "weekend"),
  MapEntry(["do gia dung", "nha bep", "kitchen", "appliance"], "kitchen"),
  MapEntry(["bao hiem", "insurance"], "shield"),
  MapEntry(["hoa don", "tien ich", "phi dich vu", "phi", "bill", "bills", "fee", "fees", "utilities"], "receipt_long"),

  // Health & Beauty
  MapEntry(["nha thuoc", "tien thuoc", "thuoc", "vitamin", "pharmacy", "medicine", "drug"], "medication"),
  MapEntry(["benh vien", "kham benh", "bac si", "phong kham", "hospital", "clinic", "doctor"], "local_hospital"),
  MapEntry(["nha khoa", "rang", "y te", "suc khoe", "medical", "health", "dental"], "medical_services"),
  MapEntry(["cat toc", "lam toc", "goi dau", "barber", "haircut", "salon"], "content_cut"),
  MapEntry(["lam dep", "spa", "massage", "my pham", "skincare", "beauty", "cosmetic", "makeup"], "spa"),
  MapEntry(["gym", "tap gym", "the hinh", "fitness", "workout"], "fitness_center"),
  MapEntry(["yoga", "thien", "meditation"], "self_improvement"),
  MapEntry(["bong da", "the thao", "cau long", "tennis", "sport", "sports"], "sports_soccer"),

  // Shopping
  MapEntry(["quan ao", "thoi trang", "giay dep", "clothes", "clothing", "fashion"], "checkroom"),
  MapEntry(["trang suc", "vang", "kim cuong", "jewelry", "gold"], "diamond"),
  MapEntry(["giao hang", "phi ship", "van chuyen", "shipping", "delivery"], "local_shipping"),
  MapEntry(["mua sam", "shopee", "lazada", "tiki", "shopping", "mall"], "shopping_bag"),

  // Entertainment
  MapEntry(["xem phim", "rap phim", "ve phim", "netflix", "cgv", "movie", "cinema"], "movie"),
  MapEntry(["am nhac", "nhac", "spotify", "concert", "music"], "music_note"),
  MapEntry(["game", "choi game", "nap game", "steam", "gaming"], "sports_esports"),
  MapEntry(["karaoke", "hat"], "mic"),
  MapEntry(["giai tri", "vui choi", "entertainment", "activities"], "theater_comedy"),

  // Travel
  MapEntry(["khach san", "homestay", "resort", "hotel", "accommodation"], "hotel"),
  MapEntry(["du lich", "ve may bay", "may bay", "chuyen bay", "travel", "flight", "vacation", "trip"], "flight"),

  // Education
  MapEntry(["sach", "nha sach", "tai lieu", "book", "books"], "menu_book"),
  MapEntry(["tieng anh", "ngoai ngu", "ielts", "toeic", "english", "language"], "translate"),
  MapEntry(["van phong pham", "stationery"], "edit_note"),
  MapEntry(["hoc tap", "hoc phi", "giao duc", "khoa hoc", "truong", "education", "school", "tuition", "study", "course"], "school"),

  // Gifts & Charity
  MapEntry(["tu thien", "quyen gop", "ung ho", "charity", "donation", "donate"], "volunteer_activism"),
  MapEntry(["hoa tuoi", "cay canh", "flower", "plant", "garden"], "local_florist"),
  MapEntry(["di chua", "cong duc", "cung duong", "temple"], "temple_buddhist"),
  MapEntry(["qua tang", "tang qua", "hieu hi", "dam cuoi", "mung cuoi", "li xi", "mung tuoi", "sinh nhat", "gift", "gifts", "wedding"], "card_giftcard"),

  // Family & Pets
  MapEntry(["thu cung", "cho", "meo", "thu y", "pet", "pets", "dog", "cat"], "pets"),
  MapEntry(["em be", "con cai", "ta sua", "tre em", "baby", "kids", "child"], "child_care"),
  MapEntry(["gia dinh", "bo me", "ong ba", "family", "parents"], "family_restroom"),
  MapEntry(["ban be", "nhom", "friends", "group", "social"], "people"),

  // Work & Tech
  MapEntry(["icloud", "google one", "cloud", "hosting", "server"], "cloud"),
  MapEntry(["dang ky goi", "goi dich vu", "thue bao", "subscription", "subscriptions"], "subscriptions"),
  MapEntry(["laptop", "may tinh", "phan mem", "cong nghe", "tech", "software", "computer"], "laptop"),
  MapEntry(["cong viec", "van phong", "freelance", "work", "office", "business", "job"], "work"),

  // Banking & Card
  MapEntry(["the tin dung", "credit card", "card"], "credit_card"),
  MapEntry(["ngan hang", "thue", "bank", "tax"], "account_balance"),
];

/// Suggests a fitting `"mi:<id>"` vector icon name for a category or objective.
/// Always returns a valid `"mi:..."` icon string — never null or `"image.png"`.
String suggestVectorIconName(
  String? name, {
  bool isIncome = false,
  bool isLoan = false,
  bool isGoal = false,
}) {
  final String norm = normalizeVietnameseText(name ?? "");
  if (norm.isEmpty) {
    if (isLoan) return "${kVectorIconPrefix}handshake";
    if (isGoal) return "${kVectorIconPrefix}savings";
    return isIncome
        ? "${kVectorIconPrefix}payments"
        : "${kVectorIconPrefix}category";
  }

  // 1. Check priority curated phrase rules first
  for (final entry in _prioritySuggestionRules) {
    for (final String keyword in entry.key) {
      if (_containsKeyword(norm, keyword)) {
        return "$kVectorIconPrefix${entry.value}";
      }
    }
  }

  // 2. Fallback: score all curated icons by longest matching normalized tag
  String? bestId;
  int bestScore = 0;
  for (final item in kCategoryVectorIcons) {
    for (final String tag in item.tags) {
      final String normTag = normalizeVietnameseText(tag);
      if (normTag.length < 3) continue;
      if (_containsKeyword(norm, normTag)) {
        final int score = normTag.length + (norm == normTag ? 50 : 0);
        if (score > bestScore) {
          bestScore = score;
          bestId = item.id;
        }
      }
    }
  }
  if (bestId != null) {
    return "$kVectorIconPrefix$bestId";
  }

  if (isLoan) return "${kVectorIconPrefix}handshake";
  if (isGoal) return "${kVectorIconPrefix}savings";
  return isIncome
      ? "${kVectorIconPrefix}payments"
      : "${kVectorIconPrefix}category";
}

bool _containsKeyword(String normalizedText, String normalizedKeyword) {
  if (normalizedKeyword.isEmpty) return false;
  if (normalizedText == normalizedKeyword) return true;
  if (normalizedKeyword.contains(' ') || normalizedKeyword.length >= 4) {
    return normalizedText.contains(normalizedKeyword);
  }
  // Short keywords (e.g. "no", "be", "xe", "gas") match whole words to avoid false positives.
  final List<String> words = normalizedText.split(' ');
  return words.contains(normalizedKeyword);
}

/// Computes a high-contrast foreground color for a vector icon inside a category badge.
Color resolveCategoryVectorIconColor(
  BuildContext context, {
  Color? categoryColor,
  Color? containerBackgroundColor,
  bool noBackground = false,
  Color? tintColor,
  bool tintEnabled = true,
}) {
  final bool isDark = Theme.of(context).brightness == Brightness.dark;
  final bool useAppTint =
      appStateSettings["colorTintCategoryIcon"] == true && tintEnabled;
  final Color baseColor = useAppTint
      ? (tintColor ?? Theme.of(context).colorScheme.primary)
      : (categoryColor ?? Theme.of(context).colorScheme.primary);

  if (noBackground) {
    if (isDark) {
      return baseColor.computeLuminance() < 0.25
          ? lightenPastel(baseColor, amount: 0.55)
          : lightenPastel(baseColor, amount: 0.28);
    } else {
      return baseColor.computeLuminance() > 0.6
          ? darkenPastel(baseColor, amount: 0.45)
          : darkenPastel(baseColor, amount: 0.15);
    }
  }

  final Color effectiveBg = containerBackgroundColor ??
      (useAppTint
          ? dynamicPastel(context, baseColor, amount: 0.5)
          : dynamicPastel(
              context,
              baseColor,
              amountLight: 0.55,
              amountDark: 0.35,
            ));

  if (effectiveBg.computeLuminance() > 0.42) {
    Color darkIcon = darkenPastel(baseColor, amount: 0.42);
    if (darkIcon.computeLuminance() > 0.35) {
      darkIcon = darkenPastel(baseColor, amount: 0.62);
    }
    return darkIcon;
  } else {
    Color lightIcon = lightenPastel(baseColor, amount: 0.72);
    if (lightIcon.computeLuminance() < 0.55) {
      lightIcon = Colors.white;
    }
    return lightIcon;
  }
}

/// Renders either a Material vector icon (`"mi:"`), an auto-suggested vector icon
/// (for null/empty/placeholder names), or a legacy PNG asset with a safe vector fallback.
Widget buildCategoryIconGraphic({
  required String? iconName,
  String? categoryName,
  bool isIncome = false,
  bool isLoan = false,
  bool isGoal = false,
  required double size,
  Color? color,
}) {
  final String? cleaned =
      iconName?.trim().replaceFirst("assets/categories/", "");

  if (isVectorIconName(cleaned)) {
    final IconData iconData = vectorIconFor(cleaned) ??
        vectorIconFor(suggestVectorIconName(
          categoryName,
          isIncome: isIncome,
          isLoan: isLoan,
          isGoal: isGoal,
        )) ??
        Icons.category_rounded;
    return Icon(
      iconData,
      size: size,
      color: color,
    );
  }

  if (isPlaceholderOrEmptyIcon(cleaned)) {
    final String suggested = suggestVectorIconName(
      categoryName,
      isIncome: isIncome,
      isLoan: isLoan,
      isGoal: isGoal,
    );
    return Icon(
      vectorIconFor(suggested) ?? Icons.category_rounded,
      size: size,
      color: color,
    );
  }

  return Image.asset(
    "assets/categories/$cleaned",
    width: size,
    height: size,
    fit: BoxFit.contain,
    errorBuilder: (_, __, ___) {
      final String suggested = suggestVectorIconName(
        categoryName,
        isIncome: isIncome,
        isLoan: isLoan,
        isGoal: isGoal,
      );
      return Icon(
        vectorIconFor(suggested) ?? Icons.category_rounded,
        size: size,
        color: color,
      );
    },
  );
}

class CategoryVectorOrAssetIcon extends StatelessWidget {
  const CategoryVectorOrAssetIcon({
    required this.iconName,
    required this.size,
    this.categoryName,
    this.isIncome = false,
    this.isLoan = false,
    this.isGoal = false,
    this.color,
    super.key,
  });

  final String? iconName;
  final double size;
  final String? categoryName;
  final bool isIncome;
  final bool isLoan;
  final bool isGoal;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final ProTokens? pro = context.maybePro;
    if (pro != null) {
      return Icon(
        lucideCategoryIconFor(
          iconName,
          categoryName: categoryName,
          isIncome: isIncome,
          isLoan: isLoan,
          isGoal: isGoal,
        ),
        size: size,
        color: color ?? proIconColor(context),
      );
    }
    return buildCategoryIconGraphic(
      iconName: iconName,
      categoryName: categoryName,
      isIncome: isIncome,
      isLoan: isLoan,
      isGoal: isGoal,
      size: size,
      color: color ??
          (Theme.of(context).brightness == Brightness.dark
              ? Theme.of(context).colorScheme.onSurface
              : Theme.of(context).colorScheme.onSecondaryContainer),
    );
  }
}
