import 'package:tahanan_cozy_mom/models/game_state.dart';
import 'package:tahanan_cozy_mom/models/phone_models.dart';
import 'package:tahanan_cozy_mom/models/toddler_models.dart';

/// Outgoing quick action option when calling Husband from the Phone app.
class OutgoingCallAction {
  const OutgoingCallAction({
    required this.actionType,
    required this.label,
    required this.subtitle,
    required this.emoji,
    this.loveDelta = 0,
    this.cashBonus = 0,
    this.schedulesGrocery = false,
  });

  final String actionType;
  final String label;
  final String subtitle;
  final String emoji;
  final int loveDelta;
  final int cashBonus;
  final bool schedulesGrocery;
}

/// Date night cutscene script displayed when celebrating a planned date.
class DateCutsceneScript {
  const DateCutsceneScript({
    required this.theme,
    required this.title,
    required this.lines,
    required this.memoryTitle,
    required this.memoryCaption,
  });

  final DateTheme theme;
  final String title;
  final List<String> lines;
  final String memoryTitle;
  final String memoryCaption;
}

/// Static scripts for husband calls, neighborhood chats, dates, toddler milestones,
/// and daily quest generators.
abstract final class DialogueCatalog {
  /// 4 Outgoing actions when Mom calls Husband.
  static const List<OutgoingCallAction> outgoingHusbandActions = [
    OutgoingCallAction(
      actionType: 'check_in',
      label: 'Sweet Check-In',
      subtitle: 'Ask how work is going (+Love)',
      emoji: '💛',
      loveDelta: 8,
    ),
    OutgoingCallAction(
      actionType: 'ask_grocery',
      label: 'Pabili on the Way Home',
      subtitle: 'Husband brings an item at 5:00 PM',
      emoji: '🛍️',
      loveDelta: 5,
      schedulesGrocery: true,
    ),
    OutgoingCallAction(
      actionType: 'request_budget',
      label: 'Extra Palengke Budget',
      subtitle: 'Gentle bonus cash for groceries',
      emoji: '💸',
      loveDelta: 2,
      cashBonus: 350,
    ),
    OutgoingCallAction(
      actionType: 'miss_you',
      label: 'Flirty "Uwi Ka Na"',
      subtitle: 'Cozy romance boost (+Big Love)',
      emoji: '😘',
      loveDelta: 12,
    ),
  ];

  /// 5 Husband incoming call scripts rotating gently across days.
  static List<IncomingCallEvent> buildHusbandIncomingCalls({
    required String husbandName,
    required String toddlerName,
    required int day,
    required int minuteOfDay,
  }) {
    return [
      IncomingCallEvent(
        id: 'call_day_${day}_lunch',
        callerName: husbandName,
        title: 'Lunch Break Call',
        greeting:
            'Hi mahal! Just stepped out for lunch — super miss ko na kayo ni $toddlerName. Kumain na ba kayo?',
        triggeredOnDay: day,
        triggeredAtMinute: minuteOfDay,
        options: [
          const CallOption(
            label: 'Bring home fresh malunggay & eggs!',
            responseText:
                'Copy po, kumander! I will swing by the palengke and drop them off at 5:00 PM.',
            loveDelta: 6,
            deliverItemId: 'malunggay',
            deliverItemQty: 2,
            schedulesDelivery: true,
          ),
          CallOption(
            label: 'Send a kiss from $toddlerName',
            responseText:
                'Awwww! My energy just shot up to 100%! Counting down to 5:00 PM.',
            loveDelta: 10,
            toddlerJoyDelta: 8,
          ),
          const CallOption(
            label: 'Rest & drink water too, love.',
            responseText:
                'Salamat, mahal. I sent a small extra ₱250 for your merienda coffee!',
            loveDelta: 8,
            energyDelta: 10,
            cashBonus: 250,
          ),
        ],
      ),
      IncomingCallEvent(
        id: 'call_day_${day}_rain',
        callerName: husbandName,
        title: 'Rainy Afternoon Check-In',
        greeting:
            'Ambon outside the office, love! Craving warm sinigang or champorado later — how is the house?',
        triggeredOnDay: day,
        triggeredAtMinute: minuteOfDay,
        options: [
          const CallOption(
            label: 'Pick up saba bananas & cocoa!',
            responseText:
                'Ooh, champorado weather! Putting saba bananas in my bag for 5:00 PM.',
            loveDelta: 7,
            deliverItemId: 'banana_saba',
            deliverItemQty: 2,
            schedulesDelivery: true,
          ),
          const CallOption(
            label: 'Drive safely home tonight!',
            responseText:
                'Will do, love. Love you both so much — see you right at dinner.',
            loveDelta: 10,
            energyDelta: 8,
          ),
        ],
      ),
      IncomingCallEvent(
        id: 'call_day_${day}_bonus',
        callerName: husbandName,
        title: 'Happy Payday Surprise',
        greeting:
            'Guess what, mahal? Team finished our milestone early and got a tiny snack bonus!',
        triggeredOnDay: day,
        triggeredAtMinute: minuteOfDay,
        options: [
          const CallOption(
            label: 'Add to our home fund!',
            responseText:
                'Smartest mom ever! Sending ₱400 straight to our household budget.',
            loveDelta: 8,
            cashBonus: 400,
          ),
          const CallOption(
            label: 'Buy salmon for date night!',
            responseText:
                'Deal! I will bring home fresh salmon at 5:00 PM. Excited!',
            loveDelta: 12,
            deliverItemId: 'salmon',
            deliverItemQty: 1,
            schedulesDelivery: true,
          ),
        ],
      ),
      IncomingCallEvent(
        id: 'call_day_${day}_toddler',
        callerName: husbandName,
        title: 'Missing Little One',
        greeting:
            'Just saw a cute baby laugh video and instantly thought of $toddlerName! What is our little star doing?',
        triggeredOnDay: day,
        triggeredAtMinute: minuteOfDay,
        options: [
          CallOption(
            label: 'Put $toddlerName on speaker!',
            responseText:
                'Hehe, "Mama! Dada!" — best sound in the whole world! +12 Love.',
            loveDelta: 12,
            toddlerJoyDelta: 14,
          ),
          const CallOption(
            label: 'Can you grab fresh milk later?',
            responseText:
                'On it! Fresh milk carton arriving with me at 5:00 PM.',
            loveDelta: 6,
            deliverItemId: 'milk',
            deliverItemQty: 1,
            schedulesDelivery: true,
          ),
        ],
      ),
      IncomingCallEvent(
        id: 'call_day_${day}_coffee',
        callerName: husbandName,
        title: 'Merienda Time Reminder',
        greeting:
            'Hey supermom! Have you taken a quiet kape break today? Don’t forget yourself while caring for us.',
        triggeredOnDay: day,
        triggeredAtMinute: minuteOfDay,
        options: [
          const CallOption(
            label: 'Having a cup right now, promise!',
            responseText:
                'Proud of you, mahal! Sent ₱200 so you can order your favorite pastry.',
            loveDelta: 9,
            energyDelta: 18,
            cashBonus: 200,
          ),
          const CallOption(
            label: 'Let’s share balcony coffee soon!',
            responseText:
                'Yes please! Best date spot in the entire barangay.',
            loveDelta: 13,
            energyDelta: 10,
          ),
        ],
      ),
    ];
  }

  /// Picks a day-appropriate husband incoming call script (including Day 6+ and anniversary-eve).
  static IncomingCallEvent incomingCallForDay({
    required String husbandName,
    required String toddlerName,
    required int day,
    required int minuteOfDay,
    int? nextAnniversaryDay,
  }) {
    if (nextAnniversaryDay != null && day == nextAnniversaryDay - 1) {
      return IncomingCallEvent(
        id: 'call_day_${day}_anniv_eve',
        callerName: husbandName,
        title: 'Anniversary-Eve Whisper',
        greeting:
            'Psst, mahal! Tomorrow is our special day! Already excited to celebrate another cozy chapter with you and $toddlerName. 💞',
        triggeredOnDay: day,
        triggeredAtMinute: minuteOfDay,
        options: [
          const CallOption(
            label: 'Pick up mango & milk for dessert!',
            responseText:
                'Consider it done, love! Bringing sweet treats home at 5:00 PM.',
            loveDelta: 12,
            deliverItemId: 'mango',
            deliverItemQty: 2,
            schedulesDelivery: true,
          ),
          const CallOption(
            label: 'Save all your hugs for tomorrow!',
            responseText:
                'Promise! Counting down every hour until our cozy staycation.',
            loveDelta: 15,
            energyDelta: 15,
          ),
        ],
      );
    }

    final scripts = buildHusbandIncomingCalls(
      husbandName: husbandName,
      toddlerName: toddlerName,
      day: day,
      minuteOfDay: minuteOfDay,
    );
    if (day >= 6) {
      scripts.add(
        IncomingCallEvent(
          id: 'call_day_${day}_milestone',
          callerName: husbandName,
          title: 'Proud of Our Tahanan',
          greeting:
              'Can you believe how warm and happy our home feels lately? You make every day glow for me and $toddlerName!',
          triggeredOnDay: day,
          triggeredAtMinute: minuteOfDay,
          options: [
            const CallOption(
              label: 'We built this together, love!',
              responseText:
                  'Best teammate for life! Sending ₱250 pang-merienda & extra hugs.',
              loveDelta: 12,
              energyDelta: 12,
              cashBonus: 250,
            ),
            const CallOption(
              label: 'Grab shrimp for pasta night!',
              responseText:
                  'Ooh, date-night pasta! Bringing suahe shrimp right at 5:00 PM.',
              loveDelta: 10,
              deliverItemId: 'shrimp',
              deliverItemQty: 1,
              schedulesDelivery: true,
            ),
          ],
        ),
      );
    }
    return scripts[(day - 1) % scripts.length];
  }

  /// Rotating Lola & Neighbor messages delivered gently on new days.
  static ChatMessage? dailyNeighborhoodMessage({
    required int day,
    required String momName,
    required String toddlerName,
  }) {
    final pool = <ChatMessage>[
      ChatMessage(
        id: 'msg_neighbor_d$day',
        senderName: 'Ate Tess (Neighbor)',
        senderRole: 'neighbor',
        text:
            'Hi $momName! Our backyard tree dropped extra ripe tomatoes today. Want a small basket?',
        day: day,
        minuteOfDay: 540,
        choices: const [
          ChatChoice(
            label: 'Yes please, Ate Tess! Salamat!',
            replyText: 'Salamat po, Ate Tess! Perfect for tonight’s soup.',
            responseText: 'Left 2 fresh tomatoes by the gate — enjoy cooking!',
            loveDelta: 2,
            addsGroceryItemId: 'tomato',
            addsGroceryQty: 2,
          ),
          ChatChoice(
            label: 'Pass by for kape sometime!',
            replyText: 'Thank you! Drop by for iced coffee whenever you are free.',
            responseText: 'Love that! Here is 1 mango from our porch too.',
            energyDelta: 10,
            addsGroceryItemId: 'mango',
            addsGroceryQty: 1,
          ),
        ],
      ),
      ChatMessage(
        id: 'msg_lola_d$day',
        senderName: 'Lola Ising',
        senderRole: 'lola',
        text:
            'Kamusta si $toddlerName? Remember to tuck a little malunggay into omelettes — they never notice and glow so bright!',
        day: day,
        minuteOfDay: 510,
        choices: [
          const ChatChoice(
            label: 'Best secret tip, Lola!',
            replyText: 'Classic Lola wisdom! Trying it again today.',
            responseText: 'Sending big hugs and ₱180 for baby treats!',
            loveDelta: 4,
            cashBonus: 180,
          ),
          ChatChoice(
            label: 'Video call tonight?',
            replyText: 'Let us video call after dinner, Lola!',
            responseText: 'Yehey! I will show $toddlerName my little sampaguita pot.',
            loveDelta: 6,
            energyDelta: 12,
          ),
        ],
      ),
      ChatMessage(
        id: 'msg_tita_d$day',
        senderName: 'Tita Nene',
        senderRole: 'neighbor',
        text:
            'Good morning, $momName! Saw fresh kangkong on sale at the palengke stall near the plaza.',
        day: day,
        minuteOfDay: 480,
        choices: const [
          ChatChoice(
            label: 'Thanks for the tip, Tita!',
            replyText: 'Salamat sa tip, Tita! Will check the Online Deals tab.',
            responseText: 'Happy cooking, dear! Drop by anytime.',
            loveDelta: 2,
            energyDelta: 8,
          ),
          ChatChoice(
            label: 'Share a bundle with me?',
            replyText: 'If you are still there, could you spare a bundle?',
            responseText: 'Of course! Sending 2 bundles of kangkong over!',
            addsGroceryItemId: 'kangkong',
            addsGroceryQty: 2,
          ),
        ],
      ),
    ];

    if (day <= 1) return null;
    return pool[(day - 2) % pool.length];
  }

  /// Cutscene scripts for each [DateTheme].
  static DateCutsceneScript dateScript(
    DateTheme theme, {
    required String momName,
    required String husbandName,
  }) {
    switch (theme) {
      case DateTheme.candlelightDinner:
        return DateCutsceneScript(
          theme: theme,
          title: 'Candlelight Dinner at Home',
          lines: [
            '$husbandName sets two warm beeswax candles beside the dining table.',
            'Soft acoustic guitar plays while steam rises from dinner.',
            '"Best restaurant in the city is always right here with you, $momName."',
          ],
          memoryTitle: 'Candlelight Table for Two',
          memoryCaption:
              'After bedtime stories, $momName and $husbandName lingered over warm dinner by candlelight.',
        );
      case DateTheme.balconyCoffee:
        return DateCutsceneScript(
          theme: theme,
          title: 'Balcony Coffee Under Fairy Lights',
          lines: [
            'Two mugs of steaming kapeng barako sit on the rattan bistro table.',
            'A gentle evening breeze sways the kalamansi leaves.',
            'Quiet laughter, soft skies, and zero rush — just pure Tahanan peace.',
          ],
          memoryTitle: 'Kapeng Barako & Stars',
          memoryCaption:
              'Warm fairy lights glowed above $momName and $husbandName as they planned dreams for next year.',
        );
      case DateTheme.movieMilkTea:
        return DateCutsceneScript(
          theme: theme,
          title: 'Sofa Movie & Milk Tea Night',
          lines: [
            'Plush throw blanket ready, wintermelon milk tea pearls bobbing happily.',
            'Halfway through the cozy rom-com, you both realize you missed the plot just chatting.',
            'Sometimes staying in is the sweetest getaway.',
          ],
          memoryTitle: 'Milk Tea & Rom-Coms',
          memoryCaption:
              'Cozy pillows, clinking ice cups, and giggles on the living room sofa.',
        );
      case DateTheme.anniversaryStaycation:
        return DateCutsceneScript(
          theme: theme,
          title: 'Anniversary Family Staycation',
          lines: [
            'Fairy lights twinkle across Tahanan like a boutique mountain cabin.',
            'Handmade paper crowns, sweet mango parfait, and a heartfelt handwritten letter.',
            'Here is to every gentle morning and warm evening still ahead!',
          ],
          memoryTitle: 'Happy Anniversary, Tahanan!',
          memoryCaption:
              'A treasured family staycation celebrating love, growth, and a glowing home.',
        );
    }
  }

  /// Toddler milestones checked automatically by [GameController].
  static const List<ToddlerMilestone> toddlerMilestones = [
    ToddlerMilestone(
      id: 'ms_first_meal',
      title: 'Yummy First Bite',
      description: 'Serve 1 home-cooked meal to your little one.',
      rewardXp: 30,
      rewardCash: 120,
      emoji: '🥣',
    ),
    ToddlerMilestone(
      id: 'ms_veggie_hero',
      title: 'Tiny Veggie Hero',
      description: 'Feed 3 nutritious Glow-veggie meals.',
      rewardXp: 50,
      rewardCash: 250,
      emoji: '🥦',
    ),
    ToddlerMilestone(
      id: 'ms_giggle_buddy',
      title: 'Giggle Champion',
      description: 'Enjoy 3 joyful playtimes together.',
      rewardXp: 40,
      rewardCash: 150,
      emoji: '🧸',
    ),
    ToddlerMilestone(
      id: 'ms_squeaky_clean',
      title: 'Bubble Bath Star',
      description: 'Give 2 gentle bubble baths.',
      rewardXp: 35,
      rewardCash: 140,
      emoji: '🫧',
    ),
    ToddlerMilestone(
      id: 'ms_sweet_dreamer',
      title: 'Cozy Napper',
      description: 'Tuck your toddler in for 2 peaceful naps.',
      rewardXp: 35,
      rewardCash: 140,
      emoji: '🌙',
    ),
    ToddlerMilestone(
      id: 'ms_glowing_heart',
      title: 'Radiant Toddler',
      description: 'Reach 92+ average happiness across all 4 meters.',
      rewardXp: 70,
      rewardCash: 350,
      emoji: '🌈',
    ),
  ];

  /// Generates 3 fresh, balanced Daily Quests for a new [day].
  static List<DailyQuest> generateDailyQuests({
    required int day,
    required String toddlerName,
    required String husbandName,
  }) {
    final templates = <DailyQuest>[
      DailyQuest(
        id: 'q_d${day}_cook',
        title: 'Warm Stove Magic',
        description: 'Cook 1 nourishing dish from the kitchen.',
        kind: 'cook',
        targetCount: 1,
        rewardCash: 160,
        rewardXp: 30,
      ),
      DailyQuest(
        id: 'q_d${day}_veggie',
        title: 'Glow Veggies Day',
        description: 'Serve a veggie-rich dish to $toddlerName.',
        kind: 'veggie',
        targetCount: 1,
        rewardCash: 190,
        rewardXp: 35,
      ),
      DailyQuest(
        id: 'q_d${day}_baon',
        title: 'Baon With Love',
        description: 'Pack a lunchbox baon for $husbandName.',
        kind: 'baon',
        targetCount: 1,
        rewardCash: 200,
        rewardXp: 35,
      ),
      DailyQuest(
        id: 'q_d${day}_chore',
        title: 'Sparkling Corners',
        description: 'Complete 2 cozy chores around Tahanan.',
        kind: 'chore',
        targetCount: 2,
        rewardCash: 180,
        rewardXp: 35,
      ),
      DailyQuest(
        id: 'q_d${day}_play',
        title: 'Sunny Playtime',
        description: 'Play with $toddlerName for extra giggles.',
        kind: 'toddler_play',
        targetCount: 1,
        rewardCash: 140,
        rewardXp: 28,
      ),
      DailyQuest(
        id: 'q_d${day}_call',
        title: 'Quick Kumusta',
        description: 'Give $husbandName a warm call or answer his.',
        kind: 'call_husband',
        targetCount: 1,
        rewardCash: 150,
        rewardXp: 28,
      ),
      DailyQuest(
        id: 'q_d${day}_feed',
        title: 'Happy Little Tummy',
        description: 'Serve 1 warm dish to $toddlerName.',
        kind: 'toddler_feed',
        targetCount: 1,
        rewardCash: 150,
        rewardXp: 30,
      ),
      DailyQuest(
        id: 'q_d${day}_bath',
        title: 'Fresh & Snuggly',
        description: 'Give $toddlerName a warm bubble bath.',
        kind: 'toddler_bath',
        targetCount: 1,
        rewardCash: 150,
        rewardXp: 28,
      ),
      DailyQuest(
        id: 'q_d${day}_bill',
        title: 'Calm Budget Check',
        description: 'Pay 1 upcoming household bill on time.',
        kind: 'bill',
        targetCount: 1,
        rewardCash: 160,
        rewardXp: 30,
      ),
      DailyQuest(
        id: 'q_d${day}_grocery',
        title: 'Palengke Run',
        description: 'Buy groceries from the Palengke or Mart.',
        kind: 'grocery',
        targetCount: 1,
        rewardCash: 150,
        rewardXp: 28,
      ),
    ];

    final start = ((day - 1) * 2) % templates.length;
    return [
      templates[start % templates.length],
      templates[(start + 3) % templates.length],
      templates[(start + 6) % templates.length],
    ];
  }

  /// Rotating outgoing call replies for warmth & replay variety.
  static String outgoingReplyVariant({
    required String actionType,
    required int seed,
    required String toddlerName,
    String? itemLabel,
    int? qty,
  }) {
    final variants = switch (actionType) {
      'check_in' => [
          'Just hearing your voice makes work lighter, mahal! See you at 5:00 PM. 💛',
          'So glad I paused to talk to you! Sending warm hugs home right now. ☕',
          'Best break of my whole shift — tell $toddlerName Dada loves them!',
        ],
      'ask_grocery' => [
          'Got it, love! I will pick up ${qty ?? 1}× ${itemLabel ?? 'groceries'} and bring it home at 5:00 PM! 🛍️',
          'Added ${qty ?? 1}× ${itemLabel ?? 'groceries'} to my bayong list — see you at 5:00 PM!',
          'Copy po, kumander! Stopping by suki for ${qty ?? 1}× ${itemLabel ?? 'groceries'} after work. 🧺',
        ],
      'request_budget' => [
          'Sent ₱350 for our palengke run! Thank you for taking such good care of us.',
          'GCash sent (₱350)! Treat yourself to a tiny merienda too, mahal. 💸',
          'Here is ₱350 extra pang-palengke — you always budget our home so wisely!',
        ],
      'miss_you' => [
          'Awww uwi na ako soon! Saving all my hugs for you and $toddlerName! 😘',
          'Counting the minutes until 5:00 PM! Miss ko na ang tawa ninyo. 💕',
          'You just made me smile in front of my desk! Extra kisses tonight, mahal.',
        ],
      _ => ['Love you always, mahal!'],
    };
    return variants[seed.abs() % variants.length];
  }

  /// Rotating baon thank-you messages from Husband.
  static String baonReplyVariant({
    required String dishName,
    required int seed,
  }) {
    final variants = [
      'Salamat sa $dishName baon, mahal! Best lunch in the office — extra love for you today! 💛',
      'Officemates are so jealous of my $dishName! Thank you for cooking with love. 🍱',
      'Every bite of $dishName feels like a hug from home. Can’t wait to see you at 5:00 PM!',
    ];
    return variants[seed.abs() % variants.length];
  }

  /// Rotating toddler mood bubbles per care action.
  static String toddlerBubbleVariant({
    required String kind,
    required int seed,
  }) {
    final variants = switch (kind) {
      'fav_meal' => ['Yum! Love it! 🥰', 'Best bite ever! ✨', 'More Mama! 💛'],
      'meal' => ['More please! 😋', 'Sarap! 🥣', 'Happy tummy! 😊'],
      'play' => ['Giggle time! 🧸', 'Again, Mama! 😆', 'Yay blocks! 🌟'],
      'bath' => ['Squeaky clean! 🫧', 'Bubble magic! 🛁', 'Fresh baby! ✨'],
      _ => ['Mama! 😊'],
    };
    return variants[seed.abs() % variants.length];
  }
}
