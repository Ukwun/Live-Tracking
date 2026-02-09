import 'dart:async';
import 'package:flutter/foundation.dart';

// ============== CHATBOT MESSAGE MODELS ==============

class ChatMessage {
  final String id;
  final String text;
  final bool isUser; // true for user, false for bot
  final DateTime timestamp;
  final String? relatedTopic; // For analytics/context
  final bool isSafetyTip;

  ChatMessage({
    required this.id,
    required this.text,
    required this.isUser,
    required this.timestamp,
    this.relatedTopic,
    this.isSafetyTip = false,
  });
}

// ============== SAFETY TIPS DATABASE ==============

class SafetyTipsDatabase {
  static const Map<String, List<String>> tipsByCategory = {
    'home_safety': [
      '🏠 Secure your home: Always lock doors and windows when away.',
      '🚨 Keep emergency numbers visible on your fridge.',
      '💡 Install motion-activated lights outside your home.',
      '🔔 Add a smart doorbell to monitor your entrance.',
    ],
    'travel_safety': [
      '🚗 Share your trip details with a trusted contact.',
      '📍 Keep location sharing enabled with family.',
      '🛣️ Plan your route in advance and tell someone.',
      '⏰ Check in regularly when traveling.',
    ],
    'personal_safety': [
      '👥 Trust your instincts about people and situations.',
      '📱 Keep your phone charged when going out.',
      '🆘 Know your local emergency numbers.',
      '🌙 Avoid being alone in unfamiliar areas at night.',
    ],
    'digital_safety': [
      '🔐 Use strong, unique passwords for each account.',
      '📲 Enable two-factor authentication on important accounts.',
      '⚠️ Be careful with personal information online.',
      '🚫 Don\'t share location with unknown contacts.',
    ],
    'emergency_preparedness': [
      '🎒 Keep an emergency kit with essentials.',
      '📋 Have important documents in a safe place.',
      '👨‍👩‍👧‍👦 Establish a family emergency plan.',
      '⚡ Know backup plans for power outages.',
    ],
  };

  static String getRandomTip(String category) {
    final tips = tipsByCategory[category] ?? tipsByCategory['personal_safety']!;
    tips.shuffle();
    return tips.first;
  }

  static String getTipForContext(String userInput) {
    final lowerInput = userInput.toLowerCase();

    if (lowerInput.contains('home') || lowerInput.contains('house')) {
      return getRandomTip('home_safety');
    }
    if (lowerInput.contains('travel') || lowerInput.contains('trip') || lowerInput.contains('drive')) {
      return getRandomTip('travel_safety');
    }
    if (lowerInput.contains('password') || lowerInput.contains('account') || lowerInput.contains('online')) {
      return getRandomTip('digital_safety');
    }
    if (lowerInput.contains('emergency') || lowerInput.contains('danger') || lowerInput.contains('help')) {
      return getRandomTip('emergency_preparedness');
    }

    return getRandomTip('personal_safety');
  }
}

// ============== CHATBOT SERVICE ==============

class ChatbotService {
  static final ChatbotService _instance = ChatbotService._internal();

  factory ChatbotService() {
    return _instance;
  }

  ChatbotService._internal();

  final List<ChatMessage> _messages = [];
  final _messagesController = StreamController<List<ChatMessage>>.broadcast();
  late String _userName;
  int _messageCount = 0;

  // Initialize chatbot
  void initialize(String userName) {
    _userName = userName;
    _messages.clear();
    _messageCount = 0;

    // Send welcome message
    final welcome = ChatMessage(
      id: '0',
      text: _getWelcomeMessage(userName),
      isUser: false,
      timestamp: DateTime.now(),
    );
    _messages.add(welcome);
    _messagesController.add(List.from(_messages));
  }

  // Get messages stream
  Stream<List<ChatMessage>> getMessagesStream() {
    return _messagesController.stream;
  }

  // Send user message and get bot response
  Future<void> sendMessage(String userText) async {
    if (userText.trim().isEmpty) return;

    _messageCount++;

    // Add user message
    final userMessage = ChatMessage(
      id: 'user_$_messageCount',
      text: userText,
      isUser: true,
      timestamp: DateTime.now(),
    );
    _messages.add(userMessage);
    _messagesController.add(List.from(_messages));

    // Simulate bot typing (100-500ms delay)
    await Future.delayed(
      Duration(milliseconds: 100 + (_messageCount % 5) * 100),
    );

    // Generate bot response
    final botResponse = _generateResponse(userText);

    final botMessage = ChatMessage(
      id: 'bot_$_messageCount',
      text: botResponse['text'] as String,
      isUser: false,
      timestamp: DateTime.now(),
      relatedTopic: botResponse['topic'] as String?,
      isSafetyTip: botResponse['isSafetyTip'] as bool? ?? false,
    );
    _messages.add(botMessage);
    _messagesController.add(List.from(_messages));

    debugPrint('🤖 Bot: ${botMessage.text}');
  }

  // Core response generation logic
  Map<String, dynamic> _generateResponse(String userInput) {
    final input = userInput.toLowerCase().trim();

    // Greeting responses
    if (_matchesPatterns(input, ['hello', 'hi', 'hey', 'greetings'])) {
      return {
        'text': '👋 Hey $_userName! How can I help you stay safe today?',
        'topic': 'greeting',
      };
    }

    // App navigation help
    if (_matchesPatterns(input, ['help', 'how', 'what', 'how do i', 'where', 'navigate'])) {
      if (input.contains('emergency') || input.contains('sos')) {
        return {
          'text':
              '🆘 To send an emergency SOS:\n1. Go to Home screen\n2. Tap the red "EMERGENCY SOS" button\n3. Confirm to alert all your emergency contacts\n\nYour location will be shared instantly!',
          'topic': 'sos_help',
        };
      }
      if (input.contains('contact')) {
        return {
          'text':
              '📱 To manage emergency contacts:\n1. Tap "Contacts" in the bottom menu\n2. Add new contacts with their phone numbers\n3. These will receive SOS alerts when you need help\n\nKeep this list updated!',
          'topic': 'contacts_help',
        };
      }
      if (input.contains('location') || input.contains('map')) {
        return {
          'text':
              '📍 Steve Finder tracks your location:\n• Home screen shows a live map\n• Set safe zones for automatic alerts\n• Family members can see your location\n• Geofence alerts notify when you leave safe areas',
          'topic': 'location_help',
        };
      }
      if (input.contains('history')) {
        return {
          'text':
              '📋 View your safety history:\n1. Tap "History" in the bottom menu\n2. See all location updates and SOS alerts\n3. Review past events and patterns\n\nThis helps you stay aware of your movements!',
          'topic': 'history_help',
        };
      }

      // Default help
      return {
        'text':
            '💡 I can help you with:\n• 🆘 Emergency SOS alerts\n• 📱 Managing emergency contacts\n• 📍 Location tracking & geofences\n• 🏠 Setting up safe zones\n• 🛡️ Safety tips\n\nWhat would you like to know?',
        'topic': 'help_menu',
      };
    }

    // Safety tips requests
    if (_matchesPatterns(input, [
      'safety',
      'tip',
      'advice',
      'safe',
      'security',
      'protect',
      'danger',
      'threat'
    ])) {
      final tip = SafetyTipsDatabase.getTipForContext(userInput);
      return {
        'text': '$tip\n\n💪 Stay safe!',
        'topic': 'safety_tip',
        'isSafetyTip': true,
      };
    }

    // Feature explanations
    if (_matchesPatterns(input, ['geofence', 'zone', 'boundary'])) {
      return {
        'text':
            '🔄 Geofencing is awesome! It automatically alerts you when:\n• You leave your home zone\n• You enter a work zone\n• You exit any custom safe area\n\nNo manual checks needed - protection 24/7! 🛡️',
        'topic': 'geofencing',
      };
    }

    if (_matchesPatterns(input, ['trust', 'person', 'instinct', 'feeling'])) {
      return {
        'text':
            '👁️ Your gut feeling matters! Trust these instincts:\n• When someone makes you uncomfortable\n• If a situation feels wrong\n• When something seems off about a place\n\nYour safety is more important than politeness. Act on it! 💛',
        'topic': 'instinct',
      };
    }

    // Motivational responses
    if (_matchesPatterns(input, ['thank', 'thanks', 'great', 'cool', 'awesome'])) {
      return {
        'text':
            '😊 You\'re awesome! Stay safe and remember - Steve Finder is always here to help. 🛡️',
        'topic': 'appreciation',
      };
    }

    // Name questions
    if (_matchesPatterns(input, ['who', 'what are you', 'your name', 'name'])) {
      return {
        'text':
            '🤖 I\'m Steve, your personal safety companion! I help you:\n• Learn safety tips\n• Navigate the app\n• Stay connected with loved ones\n• Feel confident and protected\n\nLet\'s stay safe together! 💪',
        'topic': 'identity',
      };
    }

    // Fun conversations
    if (_matchesPatterns(input, ['joke', 'funny', 'laugh'])) {
      final jokes = [
        '🤓 Why did the phone keep its location on? Because it didn\'t want to get lost! 😄',
        '😄 What do you call a secure house? A safe haven! Get it? 🏠',
        '🎭 Why is location tracking like a good friend? Because it\'s got your back! 📍',
      ];
      jokes.shuffle();
      return {
        'text': jokes.first,
        'topic': 'fun',
      };
    }

    // Encouragement
    if (_matchesPatterns(input, ['scared', 'worried', 'nervous', 'anxious'])) {
      return {
        'text':
            '💙 It\'s completely normal to feel worried. Here\'s what helps:\n• Have a safety plan (use Steve Finder!)\n• Keep emergency contacts close\n• Trust your instincts\n• Remember: you\'re never alone\n\nWe\'ve got this! 🌟',
        'topic': 'support',
      };
    }

    // Learning interests
    if (_matchesPatterns(input, ['tell me', 'teach', 'explain', 'show me'])) {
      final tip = SafetyTipsDatabase.getTipForContext(userInput);
      return {
        'text': '$tip\n\n📚 Knowledge is safety! Keep learning.',
        'topic': 'education',
        'isSafetyTip': true,
      };
    }

    // Default friendly response
    return {
      'text': _getDefaultResponse(),
      'topic': 'default',
    };
  }

  // Pattern matching helper
  bool _matchesPatterns(String input, List<String> patterns) {
    return patterns.any((pattern) => input.contains(pattern));
  }

  // Default responses (varied)
  String _getDefaultResponse() {
    final responses = [
      '💡 That\'s interesting! Did you know Steve Finder can help you set up automatic safety alerts? 🔔',
      '🤔 I\'m still learning! But I know a lot about safety. Want a tip? 🛡️',
      '✨ Great question! Try asking me about:\n• How to use features\n• Safety tips\n• Emergency alerts\n• Location tracking',
      '🌟 You\'re asking great questions! Your safety-minded approach is awesome. 💪',
      '💬 I might not understand that one, but I\'m always here to help with safety tips or app features!',
    ];

    responses.shuffle();
    return responses.first;
  }

  // Welcome message
  String _getWelcomeMessage(String userName) {
    return '👋 Hey $userName! I\'m Steve, your personal safety buddy! 🛡️\n\nI\'m here to:\n✅ Answer questions about the app\n💡 Share safety tips\n🆘 Help with emergencies\n😊 Keep you company\n\nWhat can I help you with?';
  }

  // Get all messages
  List<ChatMessage> getAllMessages() => List.from(_messages);

  // Clear conversation
  void clearChat() {
    _messages.clear();
    _messageCount = 0;
    _messages.add(
      ChatMessage(
        id: '0',
        text: _getWelcomeMessage(_userName),
        isUser: false,
        timestamp: DateTime.now(),
      ),
    );
    _messagesController.add(List.from(_messages));
  }

  // Dispose
  void dispose() {
    _messagesController.close();
  }
}
