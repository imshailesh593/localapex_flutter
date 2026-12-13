// Made-up answers for the benchmark and the browser preview. Nothing here is
// real, and nothing under lib/ imports it.

const _keywords = <(String, List<int?>)>[
  ('dentist near me', [9, 8, 8, 6, 5, 4, 4, 2]),
  ('dental clinic kothrud', [3, 2, 2, 1, 1, 1, 1, 1]),
  ('root canal pune', [12, 10, 9, 9, 8, 7, 7, 6]),
  ('teeth whitening', [6, 7, null, 8, 9, 9, 8, 11]),
  ('kids dentist', [null, null, null]),
];

const fakeComment =
    'The doctor explained every step before starting and it did not hurt at all. '
    'The clinic was clean, the staff were friendly and I was out in forty minutes. Will come back.';

Object fakeAnswer(String path, String images, int signature, {int days = 30}) {
  final now = DateTime.now().toIso8601String();
  switch (path) {
    case '/locations':
      return [
        for (var i = 0; i < 3; i++)
          {
            'id': 'loc$i',
            'store_name': ['Maveric Dental Care', 'Maveric Dental Baner', 'Maveric Smile Studio'][i],
            'city': 'Pune',
            'category': 'Dentist',
            'is_managed': true,
            'gbp_location_id': 'g$i',
            'funnel_slug': 'bench-$i',
            'google_rating': 4.7,
            'google_review_count': 312,
            'avg_rating': 4.7,
            'total': 312,
          },
      ];
    case '/locations/overview':
      return [
        for (var i = 0; i < 3; i++)
          {
            'id': 'loc$i',
            'rank_position': 2,
            'rank_keyword': 'dentist near me',
            'total_reviews': 312,
            'response_rate': 92,
            'pending_suggestions': 0,
          },
      ];
    case '/locations/allowance':
      return {
        'limit': 3,
        'used': 3,
        'plan': 'Growth',
        'locked': false,
        'features': {'graphic_generation': true, 'video_scripts': true},
      };
    case '/reviews/stats':
      return {'avg_rating': 4.7, 'total': 312, 'unread': 3, 'routed': 1};
    case '/reviews':
      return [
        for (var i = 0; i < 20; i++)
          {
            'id': 'r$i',
            'rating': 5 - i % 3,
            'reviewer_name': ['Priya Kulkarni', 'Rohan Shinde', 'Anjali Deshpande', 'Sameer Joshi'][i % 4],
            'google_review_id': 'g$i',
            'status': i < 6 ? 'pending' : 'responded',
            'google_reply': i < 6 ? null : 'Thank you! See you at your next check-up.',
            'created_at': DateTime.now().subtract(Duration(hours: 9 * i + 2)).toIso8601String(),
            'comment': '$fakeComment ($i)',
            'sentiment': ['positive', 'neutral', 'negative'][i % 3],
          },
      ];
    case '/qa':
      return [
        for (var i = 0; i < 40; i++)
          {
            'id': 'q$i',
            'question': 'Are you open on Sunday for appointment number $i?',
            'answer': i.isEven ? 'Yes, from 10 am to 2 pm. Please call ahead.' : '',
            'status': 'open',
            'created_at': now,
          },
      ];
    case '/creatives':
      return {
        'assets': [
          for (var i = 0; i < 24; i++)
            {
              'id': 'c$i', 'media_id': 'm$i', 'type': 'graphic', 'title': 'Festival offer $i',
              'prompt': 'Free check-up with every cleaning', 'status': 'completed',
              // The server signs a fresh link on every request.
              'image_url': '$images/m$i?signature=$signature',
            },
          for (final (i, st) in ['completed', 'processing', 'failed'].indexed)
            {
              'id': 'v$i',
              'media_id': 'mv$i',
              'type': 'video',
              'title': ['Diwali smile offer', 'Sunday hours', 'New clinic'][i],
              'prompt': 'x',
              'status': st,
              'duration_seconds': 8,
              'aspect_ratio': '9:16',
              'video_url': st == 'completed' ? '$images/mv$i' : null,
            },
          {
            'id': 's0',
            'type': 'video_script',
            'title': 'Cleaning does not hurt',
            'duration_seconds': 30,
            'language': 'English',
            'parsed_content': {
              'hook': 'Scared of the dentist? You won’t be here.',
              'scenes': [
                {'time': '0-5s', 'visual': 'Nervous patient in the waiting room', 'voiceover': 'We get it.'},
                {'time': '5-20s', 'visual': 'The doctor explains the cleaning', 'voiceover': 'No surprises, no pain.'},
              ],
              'cta': 'Call to book',
              'caption': 'x',
            },
          },
        ],
        'quotas': {
          'graphic_generation': true,
          'graphics_used': 3,
          'graphics_limit': 10,
          'video_scripts': true,
          'scripts_used': 2,
          'scripts_limit': 10,
          'video_credits': 4,
        },
      };
    case '/creatives/suggestions':
      return {
        'suggestions': [
          for (final t in ['Christmas & Year-End Sale', 'New Year Celebration', 'Weekend offer poster'])
            {
              'title': t,
              'badge': 'In 12 days',
              'kind': 'festival',
              'graphic_prompt': '$t greeting with our offer',
              'video_goal': '$t reel',
            },
        ],
        'business_context': null,
      };
    case '/rank-tracker':
      return [
        for (final (i, (word, rank)) in _keywords.indexed)
          {
            'id': 't$i',
            'location_id': 'loc0',
            'keyword': word,
            'latest_rank': {'rank_position': rank.last, 'checked_at': now},
          },
      ];
    case '/creatives/business/loc0' || '/creatives/business/loc1' || '/creatives/business/loc2':
      return {
        'profile': {
          'location_id': path.split('/').last,
          'name': 'Maveric Dental Care',
          'tagline': 'Dental clinic in Kothrud',
          'services': ['Root canal', 'Teeth whitening', 'Braces', 'Implants'],
          'phone': '020 2545 1180',
          'address': 'Shop 4, Shivtirth Complex, Paud Road, Kothrud, Pune 411038',
          'brand_color': '#0e6b57',
          'logo_url': null,
          'gbp_connected': true,
          'google_synced': true,
          'missing': ['logo'],
        },
      };
    case '/billing/all-plans':
      return [
        {
          'tier': 'starter',
          'name': 'Basic',
          'description': 'For one shop getting started',
          'features': [
            '1 location',
            'Google Business Profile sync',
            'Reviews inbox',
            'Review requests over WhatsApp',
            'Performance insights & trends',
            'Rank tracking for 3 keywords',
            'Email support',
          ],
        },
        {
          'tier': 'growth',
          'name': 'Growth',
          'description': 'For shops that want to climb Google',
          'features': [
            '3 locations',
            'Everything in Basic',
            '150 AI review replies/mo',
            'Competitor analysis & how to overtake them',
            'Monthly business audit',
            'Autopilot posts & Q&A answers',
            '10 promo video scripts/mo',
            'Rank tracking for 10 keywords',
            'Priority email support',
          ],
        },
        {
          'tier': 'pro',
          'name': 'Pro',
          'description': 'For several branches',
          'features': [
            '10 locations',
            'Everything in Growth',
            'Citation management',
            'Rank tracking for 25 keywords',
            '300 AI review replies/mo',
            '10 AI business graphics/mo',
            '30 promo video scripts/mo',
            '10 team members',
          ],
        },
        {
          'tier': 'enterprise',
          'name': 'Enterprise',
          'description': '',
          'features': [
            'Up to 25 locations',
            'Everything in Pro',
            '40 AI graphics & 100 promo scripts/mo',
            '10 monthly video generation credits included',
            'White-label dashboard',
            'Dedicated account manager',
            'Rank tracking for 100 keywords',
            'SLA',
          ],
        },
      ];
    case '/billing/usage':
      return {
        'limits': {'locations': 3, 'users': 5, 'reviews': 1000, 'ai_replies_per_month': 150, 'graphics_per_month': 0, 'video_scripts_per_month': 10},
        'usage': {'locations': 3, 'users': 2, 'reviews': 128, 'ai_replies_per_month': 124, 'graphics_per_month': 0, 'video_scripts_per_month': 2},
      };
    case '/billing/video-addons':
      return {
        'packs': [
          for (final n in [5, 15, 50]) {'key': 'video_pack_$n', 'credits': n},
        ],
      };
    case '/billing/graphic-packs':
      return {
        'packs': [
          for (final n in [10, 30, 100]) {'key': 'graphic_pack_$n', 'graphics': n},
        ],
      };
    case '/billing/store/sync':
      return {'result': 'applied'};
    case '/notifications':
      return [
        for (var i = 0; i < 30; i++)
          {
            'id': 'n$i',
            'type': 'new_review',
            'title': 'New review',
            'body': fakeComment,
            'is_read': i > 4,
            'created_at': now,
          },
      ];
    case '/competitors':
      return [
        for (var i = 0; i < 12; i++)
          {
            'id': 'k$i',
            'competitor_name': 'Competitor $i',
            'current_rating': 4.1 + i % 8 / 10,
            'review_count': 90 + i * 20,
          },
      ];
  }
  if (path.startsWith('/rank-tracker/') && path.endsWith('/history')) {
    final rank = _keywords[int.parse(path.split('/')[2].substring(1))].$2;
    return [
      for (final (i, r) in rank.reversed.indexed)
        {'rank_position': r, 'checked_at': DateTime.now().subtract(Duration(days: 7 * i)).toIso8601String()},
    ];
  }
  if (path.endsWith('/insights')) {
    final today = DateTime.now();
    Map<String, Object> metric(String name, int base) => {
          'metric': name,
          'daily': [
            for (var i = days - 1; i >= 0; i--)
              {
                'date': today.subtract(Duration(days: i)).toIso8601String().split('T').first,
                'value': i < 2 ? 0 : base + (base * ((days - i) % 7)) ~/ 9 + (days - i) * base ~/ (days * 2),
              }
          ],
        };
    final views = [
      metric('BUSINESS_IMPRESSIONS_DESKTOP_MAPS', 2),
      metric('BUSINESS_IMPRESSIONS_DESKTOP_SEARCH', 3),
      metric('BUSINESS_IMPRESSIONS_MOBILE_MAPS', 30),
      metric('BUSINESS_IMPRESSIONS_MOBILE_SEARCH', 39),
    ];
    int total(int i) => (views[i]['daily']! as List).fold(0, (sum, d) => sum + (d as Map)['value'] as int);
    final maps = total(0) + total(2), search = total(1) + total(3);
    return {
      'summary': {
        'total_views': maps + search, 'total_searches': search, 'total_map_views': maps,
        'total_calls': 86, 'total_directions': 214, 'total_website_clicks': 41,
        'views_change_pct': 12, 'searches_change_pct': 4, 'calls_change_pct': 9, 'directions_change_pct': -3,
      },
      'metrics': views,
    };
  }
  if (path.endsWith('/keywords')) {
    return {
      'split': {'discovery_pct': 64, 'brand_pct': 36},
      'keywords': [
        for (var i = 0; i < 10; i++) {'keyword': 'dentist $i', 'impressions': 400 - i * 30},
      ],
      'gaps': <Object>[],
    };
  }
  if (path.endsWith('/ai-reply')) {
    return {'ai_response': 'Thank you, Priya! We’re glad the visit was comfortable. See you at your next check-up.'};
  }
  if (path.endsWith('/seo-audit')) return {'score': 82, 'priority_actions': <Object>[]};
  return {'data': <Object>[]};
}
