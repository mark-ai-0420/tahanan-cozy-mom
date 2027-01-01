import 'package:tahanan_cozy_mom/models/json_helpers.dart';
import 'package:tahanan_cozy_mom/models/recipe_models.dart';

/// Romantic & family date night themes that unlock keepsake memories.
enum DateTheme {
  candlelightDinner,
  balconyCoffee,
  movieMilkTea,
  anniversaryStaycation;

  String get label {
    switch (this) {
      case DateTheme.candlelightDinner:
        return 'Candlelight Dinner';
      case DateTheme.balconyCoffee:
        return 'Balcony Coffee';
      case DateTheme.movieMilkTea:
        return 'Movie & Milk Tea';
      case DateTheme.anniversaryStaycation:
        return 'Anniversary Staycation';
    }
  }

  String get description {
    switch (this) {
      case DateTheme.candlelightDinner:
        return 'Home-cooked sinigang or pasta with warm amber candles at home.';
      case DateTheme.balconyCoffee:
        return 'Quiet breeze, kapeng barako, and soft fairy lights under the stars.';
      case DateTheme.movieMilkTea:
        return 'Cozy sofa blanket, rom-com movie marathon, and wintermelon milk tea.';
      case DateTheme.anniversaryStaycation:
        return 'Full family pampering weekend celebrating another sweet year together!';
    }
  }

  int get cost {
    switch (this) {
      case DateTheme.candlelightDinner:
        return 450;
      case DateTheme.balconyCoffee:
        return 250;
      case DateTheme.movieMilkTea:
        return 350;
      case DateTheme.anniversaryStaycation:
        return 1200;
    }
  }

  double get loveGain {
    switch (this) {
      case DateTheme.candlelightDinner:
        return 18.0;
      case DateTheme.balconyCoffee:
        return 14.0;
      case DateTheme.movieMilkTea:
        return 15.0;
      case DateTheme.anniversaryStaycation:
        return 30.0;
    }
  }

  String get emoji {
    switch (this) {
      case DateTheme.candlelightDinner:
        return '🕯️';
      case DateTheme.balconyCoffee:
        return '☕';
      case DateTheme.movieMilkTea:
        return '🧋';
      case DateTheme.anniversaryStaycation:
        return '💞';
    }
  }
}

/// Interactive reply option attached to an incoming chat message.
class ChatChoice {
  const ChatChoice({
    required this.label,
    required this.replyText,
    required this.responseText,
    this.loveDelta = 0,
    this.cashBonus = 0,
    this.energyDelta = 0,
    this.addsGroceryItemId,
    this.addsGroceryQty = 0,
  });

  final String label;
  final String replyText;
  final String responseText;
  final int loveDelta;
  final int cashBonus;
  final int energyDelta;
  final String? addsGroceryItemId;
  final int addsGroceryQty;

  ChatChoice copyWith({
    String? label,
    String? replyText,
    String? responseText,
    int? loveDelta,
    int? cashBonus,
    int? energyDelta,
    String? addsGroceryItemId,
    int? addsGroceryQty,
  }) {
    return ChatChoice(
      label: label ?? this.label,
      replyText: replyText ?? this.replyText,
      responseText: responseText ?? this.responseText,
      loveDelta: loveDelta ?? this.loveDelta,
      cashBonus: cashBonus ?? this.cashBonus,
      energyDelta: energyDelta ?? this.energyDelta,
      addsGroceryItemId: addsGroceryItemId ?? this.addsGroceryItemId,
      addsGroceryQty: addsGroceryQty ?? this.addsGroceryQty,
    );
  }

  Map<String, dynamic> toJson() => {
        'label': label,
        'replyText': replyText,
        'responseText': responseText,
        'loveDelta': loveDelta,
        'cashBonus': cashBonus,
        'energyDelta': energyDelta,
        'addsGroceryItemId': addsGroceryItemId,
        'addsGroceryQty': addsGroceryQty,
      };

  factory ChatChoice.fromJson(Map<String, dynamic> json) {
    return ChatChoice(
      label: readString(json, 'label', 'Reply warmly'),
      replyText: readString(json, 'replyText', 'Salamat!'),
      responseText: readString(json, 'responseText', 'Ingat kayo palagi!'),
      loveDelta: readInt(json, 'loveDelta', 0),
      cashBonus: readInt(json, 'cashBonus', 0),
      energyDelta: readInt(json, 'energyDelta', 0),
      addsGroceryItemId: readNullableString(json, 'addsGroceryItemId'),
      addsGroceryQty: readInt(json, 'addsGroceryQty', 0),
    );
  }
}

/// Family chat message thread entry.
class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.senderName,
    required this.senderRole,
    required this.text,
    required this.day,
    required this.minuteOfDay,
    this.isFromPlayer = false,
    this.isRead = false,
    this.choices = const [],
    this.selectedChoiceIndex,
  });

  final String id;
  final String senderName;
  final String senderRole;
  final String text;
  final int day;
  final int minuteOfDay;
  final bool isFromPlayer;
  final bool isRead;
  final List<ChatChoice> choices;
  final int? selectedChoiceIndex;

  bool get hasUnansweredChoices =>
      !isFromPlayer && choices.isNotEmpty && selectedChoiceIndex == null;

  ChatMessage copyWith({
    String? id,
    String? senderName,
    String? senderRole,
    String? text,
    int? day,
    int? minuteOfDay,
    bool? isFromPlayer,
    bool? isRead,
    List<ChatChoice>? choices,
    int? selectedChoiceIndex,
    bool clearSelectedChoice = false,
  }) {
    return ChatMessage(
      id: id ?? this.id,
      senderName: senderName ?? this.senderName,
      senderRole: senderRole ?? this.senderRole,
      text: text ?? this.text,
      day: day ?? this.day,
      minuteOfDay: minuteOfDay ?? this.minuteOfDay,
      isFromPlayer: isFromPlayer ?? this.isFromPlayer,
      isRead: isRead ?? this.isRead,
      choices: choices ?? this.choices,
      selectedChoiceIndex: clearSelectedChoice
          ? null
          : (selectedChoiceIndex ?? this.selectedChoiceIndex),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'senderName': senderName,
        'senderRole': senderRole,
        'text': text,
        'day': day,
        'minuteOfDay': minuteOfDay,
        'isFromPlayer': isFromPlayer,
        'isRead': isRead,
        'choices': choices.map((c) => c.toJson()).toList(),
        'selectedChoiceIndex': selectedChoiceIndex,
      };

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    return ChatMessage(
      id: readString(json, 'id', 'msg_0'),
      senderName: readString(json, 'senderName', 'Lola'),
      senderRole: readString(json, 'senderRole', 'lola'),
      text: readString(json, 'text', ''),
      day: readInt(json, 'day', 1).clamp(1, 99999),
      minuteOfDay: readInt(json, 'minuteOfDay', 420).clamp(0, 1439),
      isFromPlayer: readBool(json, 'isFromPlayer'),
      isRead: readBool(json, 'isRead'),
      choices: readObjectList(json, 'choices')
          .map(ChatChoice.fromJson)
          .toList(),
      selectedChoiceIndex: readNullableInt(json, 'selectedChoiceIndex'),
    );
  }
}

/// Interactive choice shown during an incoming phone call from Husband.
class CallOption {
  const CallOption({
    required this.label,
    required this.responseText,
    this.loveDelta = 0,
    this.toddlerJoyDelta = 0,
    this.energyDelta = 0,
    this.cashBonus = 0,
    this.deliverItemId,
    this.deliverItemQty = 0,
    this.schedulesDelivery = false,
  });

  final String label;
  final String responseText;
  final int loveDelta;
  final int toddlerJoyDelta;
  final int energyDelta;
  final int cashBonus;
  final String? deliverItemId;
  final int deliverItemQty;
  final bool schedulesDelivery;

  CallOption copyWith({
    String? label,
    String? responseText,
    int? loveDelta,
    int? toddlerJoyDelta,
    int? energyDelta,
    int? cashBonus,
    String? deliverItemId,
    int? deliverItemQty,
    bool? schedulesDelivery,
  }) {
    return CallOption(
      label: label ?? this.label,
      responseText: responseText ?? this.responseText,
      loveDelta: loveDelta ?? this.loveDelta,
      toddlerJoyDelta: toddlerJoyDelta ?? this.toddlerJoyDelta,
      energyDelta: energyDelta ?? this.energyDelta,
      cashBonus: cashBonus ?? this.cashBonus,
      deliverItemId: deliverItemId ?? this.deliverItemId,
      deliverItemQty: deliverItemQty ?? this.deliverItemQty,
      schedulesDelivery: schedulesDelivery ?? this.schedulesDelivery,
    );
  }

  Map<String, dynamic> toJson() => {
        'label': label,
        'responseText': responseText,
        'loveDelta': loveDelta,
        'toddlerJoyDelta': toddlerJoyDelta,
        'energyDelta': energyDelta,
        'cashBonus': cashBonus,
        'deliverItemId': deliverItemId,
        'deliverItemQty': deliverItemQty,
        'schedulesDelivery': schedulesDelivery,
      };

  factory CallOption.fromJson(Map<String, dynamic> json) {
    return CallOption(
      label: readString(json, 'label', 'Say I love you'),
      responseText: readString(json, 'responseText', 'Love you too!'),
      loveDelta: readInt(json, 'loveDelta', 0),
      toddlerJoyDelta: readInt(json, 'toddlerJoyDelta', 0),
      energyDelta: readInt(json, 'energyDelta', 0),
      cashBonus: readInt(json, 'cashBonus', 0),
      deliverItemId: readNullableString(json, 'deliverItemId'),
      deliverItemQty: readInt(json, 'deliverItemQty', 0),
      schedulesDelivery: readBool(json, 'schedulesDelivery'),
    );
  }
}

/// Active incoming call ringing on Mom's cozy pastel smartphone.
class IncomingCallEvent {
  const IncomingCallEvent({
    required this.id,
    required this.callerName,
    this.callerRole = 'husband',
    required this.title,
    required this.greeting,
    required this.options,
    required this.triggeredOnDay,
    required this.triggeredAtMinute,
  });

  final String id;
  final String callerName;
  final String callerRole;
  final String title;
  final String greeting;
  final List<CallOption> options;
  final int triggeredOnDay;
  final int triggeredAtMinute;

  IncomingCallEvent copyWith({
    String? id,
    String? callerName,
    String? callerRole,
    String? title,
    String? greeting,
    List<CallOption>? options,
    int? triggeredOnDay,
    int? triggeredAtMinute,
  }) {
    return IncomingCallEvent(
      id: id ?? this.id,
      callerName: callerName ?? this.callerName,
      callerRole: callerRole ?? this.callerRole,
      title: title ?? this.title,
      greeting: greeting ?? this.greeting,
      options: options ?? this.options,
      triggeredOnDay: triggeredOnDay ?? this.triggeredOnDay,
      triggeredAtMinute: triggeredAtMinute ?? this.triggeredAtMinute,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'callerName': callerName,
        'callerRole': callerRole,
        'title': title,
        'greeting': greeting,
        'options': options.map((o) => o.toJson()).toList(),
        'triggeredOnDay': triggeredOnDay,
        'triggeredAtMinute': triggeredAtMinute,
      };

  factory IncomingCallEvent.fromJson(Map<String, dynamic> json) {
    return IncomingCallEvent(
      id: readString(json, 'id', 'call_0'),
      callerName: readString(json, 'callerName', 'Paolo'),
      callerRole: readString(json, 'callerRole', 'husband'),
      title: readString(json, 'title', 'Quick Check-In'),
      greeting: readString(json, 'greeting', 'Hi mahal! How is home?'),
      options: readObjectList(json, 'options')
          .map(CallOption.fromJson)
          .toList(),
      triggeredOnDay: readInt(json, 'triggeredOnDay', 1).clamp(1, 99999),
      triggeredAtMinute: readInt(json, 'triggeredAtMinute', 780).clamp(0, 1439),
    );
  }
}

/// Scheduled date night or anniversary celebration.
class PlannedDate {
  const PlannedDate({
    required this.id,
    required this.theme,
    required this.title,
    required this.scheduledDay,
    this.isCelebrated = false,
    this.isAnniversary = false,
    this.memoryUnlockedId,
  });

  final String id;
  final DateTheme theme;
  final String title;
  final int scheduledDay;
  final bool isCelebrated;
  final bool isAnniversary;
  final String? memoryUnlockedId;

  PlannedDate copyWith({
    String? id,
    DateTheme? theme,
    String? title,
    int? scheduledDay,
    bool? isCelebrated,
    bool? isAnniversary,
    String? memoryUnlockedId,
  }) {
    return PlannedDate(
      id: id ?? this.id,
      theme: theme ?? this.theme,
      title: title ?? this.title,
      scheduledDay: (scheduledDay ?? this.scheduledDay).clamp(1, 99999),
      isCelebrated: isCelebrated ?? this.isCelebrated,
      isAnniversary: isAnniversary ?? this.isAnniversary,
      memoryUnlockedId: memoryUnlockedId ?? this.memoryUnlockedId,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'theme': theme.name,
        'title': title,
        'scheduledDay': scheduledDay,
        'isCelebrated': isCelebrated,
        'isAnniversary': isAnniversary,
        'memoryUnlockedId': memoryUnlockedId,
      };

  factory PlannedDate.fromJson(Map<String, dynamic> json) {
    final theme = readEnum(
      DateTheme.values,
      json['theme'],
      DateTheme.candlelightDinner,
    );
    return PlannedDate(
      id: readString(json, 'id', 'date_0'),
      theme: theme,
      title: readString(json, 'title', theme.label),
      scheduledDay: readInt(json, 'scheduledDay', 1).clamp(1, 99999),
      isCelebrated: readBool(json, 'isCelebrated'),
      isAnniversary: readBool(json, 'isAnniversary'),
      memoryUnlockedId: readNullableString(json, 'memoryUnlockedId'),
    );
  }
}

/// Polaroid-style keepsake saved in the Family Memories gallery.
class FamilyMemory {
  const FamilyMemory({
    required this.id,
    required this.title,
    required this.caption,
    required this.day,
    this.theme,
    this.emoji = '📸',
    this.category = 'date',
  });

  final String id;
  final String title;
  final String caption;
  final int day;
  final DateTheme? theme;
  final String emoji;
  final String category;

  FamilyMemory copyWith({
    String? id,
    String? title,
    String? caption,
    int? day,
    DateTheme? theme,
    bool clearTheme = false,
    String? emoji,
    String? category,
  }) {
    return FamilyMemory(
      id: id ?? this.id,
      title: title ?? this.title,
      caption: caption ?? this.caption,
      day: day ?? this.day,
      theme: clearTheme ? null : (theme ?? this.theme),
      emoji: emoji ?? this.emoji,
      category: category ?? this.category,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'caption': caption,
        'day': day,
        'theme': theme?.name,
        'emoji': emoji,
        'category': category,
      };

  factory FamilyMemory.fromJson(Map<String, dynamic> json) {
    final rawTheme = readNullableString(json, 'theme');
    return FamilyMemory(
      id: readString(json, 'id', 'mem_0'),
      title: readString(json, 'title', 'Sweet Memory'),
      caption: readString(json, 'caption'),
      day: readInt(json, 'day', 1).clamp(1, 99999),
      theme: rawTheme == null
          ? null
          : readEnum(DateTheme.values, rawTheme, DateTheme.candlelightDinner),
      emoji: readString(json, 'emoji', '📸'),
      category: readString(json, 'category', 'date'),
    );
  }
}

/// Complete smartphone, husband relationship, dates, and memories state.
class PhoneState {
  const PhoneState({
    required this.husbandName,
    this.loveScore = 76.0,
    this.husbandAtWork = false,
    this.baonPackedToday = false,
    this.baonQuality,
    this.pendingHusbandDelivery = const {},
    this.calledHusbandToday = false,
    this.budgetRequestedToday = false,
    this.pabiliCountToday = 0,
    this.missYouCountToday = 0,
    this.activeIncomingCall,
    this.messages = const [],
    this.plannedDates = const [],
    this.nextAnniversaryDay = 14,
    this.memories = const [],
    this.incomingCallCount = 0,
    this.lastIncomingCallDay = 0,
  });

  static const int maxPabiliPerDay = 2;
  static const int maxMissYouPerDay = 2;

  final String husbandName;
  final double loveScore;
  final bool husbandAtWork;
  final bool baonPackedToday;
  final MealQuality? baonQuality;
  final Map<String, int> pendingHusbandDelivery;
  final bool calledHusbandToday;
  final bool budgetRequestedToday;
  final int pabiliCountToday;
  final int missYouCountToday;
  final IncomingCallEvent? activeIncomingCall;
  final List<ChatMessage> messages;
  final List<PlannedDate> plannedDates;
  final int nextAnniversaryDay;
  final List<FamilyMemory> memories;
  final int incomingCallCount;
  final int lastIncomingCallDay;

  bool get canRequestBudgetToday => !budgetRequestedToday;
  int get remainingPabiliToday =>
      (maxPabiliPerDay - pabiliCountToday).clamp(0, maxPabiliPerDay);
  bool get canMissYouToday => missYouCountToday < maxMissYouPerDay;

  PhoneState copyWith({
    String? husbandName,
    double? loveScore,
    bool? husbandAtWork,
    bool? baonPackedToday,
    MealQuality? baonQuality,
    bool clearBaonQuality = false,
    Map<String, int>? pendingHusbandDelivery,
    bool? calledHusbandToday,
    bool? budgetRequestedToday,
    int? pabiliCountToday,
    int? missYouCountToday,
    IncomingCallEvent? activeIncomingCall,
    bool clearActiveIncomingCall = false,
    List<ChatMessage>? messages,
    List<PlannedDate>? plannedDates,
    int? nextAnniversaryDay,
    List<FamilyMemory>? memories,
    int? incomingCallCount,
    int? lastIncomingCallDay,
  }) {
    return PhoneState(
      husbandName: husbandName ?? this.husbandName,
      loveScore: (loveScore ?? this.loveScore).clamp(0.0, 100.0),
      husbandAtWork: husbandAtWork ?? this.husbandAtWork,
      baonPackedToday: baonPackedToday ?? this.baonPackedToday,
      baonQuality: clearBaonQuality ? null : (baonQuality ?? this.baonQuality),
      pendingHusbandDelivery:
          pendingHusbandDelivery ?? this.pendingHusbandDelivery,
      calledHusbandToday: calledHusbandToday ?? this.calledHusbandToday,
      budgetRequestedToday: budgetRequestedToday ?? this.budgetRequestedToday,
      pabiliCountToday: (pabiliCountToday ?? this.pabiliCountToday).clamp(0, 99),
      missYouCountToday:
          (missYouCountToday ?? this.missYouCountToday).clamp(0, 99),
      activeIncomingCall: clearActiveIncomingCall
          ? null
          : (activeIncomingCall ?? this.activeIncomingCall),
      messages: messages ?? this.messages,
      plannedDates: plannedDates ?? this.plannedDates,
      nextAnniversaryDay: (nextAnniversaryDay ?? this.nextAnniversaryDay).clamp(
        1,
        99999,
      ),
      memories: memories ?? this.memories,
      incomingCallCount: incomingCallCount ?? this.incomingCallCount,
      lastIncomingCallDay: lastIncomingCallDay ?? this.lastIncomingCallDay,
    );
  }

  Map<String, dynamic> toJson() => {
        'husbandName': husbandName,
        'loveScore': loveScore,
        'husbandAtWork': husbandAtWork,
        'baonPackedToday': baonPackedToday,
        'baonQuality': baonQuality?.name,
        'pendingHusbandDelivery': pendingHusbandDelivery,
        'calledHusbandToday': calledHusbandToday,
        'budgetRequestedToday': budgetRequestedToday,
        'pabiliCountToday': pabiliCountToday,
        'missYouCountToday': missYouCountToday,
        'activeIncomingCall': activeIncomingCall?.toJson(),
        'messages': messages.map((m) => m.toJson()).toList(),
        'plannedDates': plannedDates.map((d) => d.toJson()).toList(),
        'nextAnniversaryDay': nextAnniversaryDay,
        'memories': memories.map((m) => m.toJson()).toList(),
        'incomingCallCount': incomingCallCount,
        'lastIncomingCallDay': lastIncomingCallDay,
      };

  factory PhoneState.fromJson(Map<String, dynamic> json) {
    final rawBaonQuality = readNullableString(json, 'baonQuality');
    final callMap = readMap(json, 'activeIncomingCall');
    return PhoneState(
      husbandName: readString(json, 'husbandName', 'Paolo'),
      loveScore: readDouble(json, 'loveScore', 76.0).clamp(0.0, 100.0),
      husbandAtWork: readBool(json, 'husbandAtWork'),
      baonPackedToday: readBool(json, 'baonPackedToday'),
      baonQuality: rawBaonQuality == null
          ? null
          : readEnum(MealQuality.values, rawBaonQuality, MealQuality.warm),
      pendingHusbandDelivery: readStringIntMap(json, 'pendingHusbandDelivery'),
      calledHusbandToday: readBool(json, 'calledHusbandToday'),
      budgetRequestedToday: readBool(json, 'budgetRequestedToday'),
      pabiliCountToday: readInt(json, 'pabiliCountToday', 0).clamp(0, 99),
      missYouCountToday: readInt(json, 'missYouCountToday', 0).clamp(0, 99),
      activeIncomingCall:
          callMap == null ? null : IncomingCallEvent.fromJson(callMap),
      messages: readObjectList(json, 'messages')
          .map(ChatMessage.fromJson)
          .toList(),
      plannedDates: readObjectList(json, 'plannedDates')
          .map(PlannedDate.fromJson)
          .toList(),
      nextAnniversaryDay: readInt(json, 'nextAnniversaryDay', 14).clamp(1, 99999),
      memories: readObjectList(json, 'memories')
          .map(FamilyMemory.fromJson)
          .toList(),
      incomingCallCount: readInt(json, 'incomingCallCount', 0),
      lastIncomingCallDay: readInt(json, 'lastIncomingCallDay', 0),
    );
  }
}
