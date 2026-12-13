#!/usr/bin/env python3
"""Creates everything the app expects in RevenueCat. Safe to run again: it
only adds what is missing.

    python3 tool/revenuecat_setup.py                 set everything up
    python3 tool/revenuecat_setup.py --push-to-apple also create the products in
                                                     App Store Connect

It asks for a secret API key, version V2, from RevenueCat > API keys, with
read and write access to project configuration. The key is not saved or shown.

What it writes, both ignored by git:
    tool/store_keys.json   the two public app keys, read by tool/release.sh
    tool/server.env        the webhook password, to add to the server's .env
"""
import getpass, json, os, pathlib, secrets, sys, time, urllib.error, urllib.request

API = os.environ.get('REVENUECAT_API', 'https://api.revenuecat.com/v2')
HERE = pathlib.Path(os.environ.get('REVENUECAT_OUT', pathlib.Path(__file__).parent))
BUNDLE = 'in.mavericinfotech.localapex'
WEBHOOK = 'https://localapex.online/api/v1/billing/store/webhook'
GROUP = 'LocalApex Plans'

PLANS = [('starter', 'Basic'), ('growth', 'Growth'), ('pro', 'Pro')]
PERIODS = [('monthly', 'Monthly', '$rc_monthly', 'ONE_MONTH'), ('yearly', 'Yearly', '$rc_annual', 'ONE_YEAR')]
# The keys match the packs on the server, which reads them from the product id.
PACKS = [('graphic_pack_10', '10 graphics'), ('graphic_pack_30', '30 graphics'), ('graphic_pack_100', '100 graphics'),
         ('video_pack_5', '5 videos'), ('video_pack_15', '15 videos'), ('video_pack_50', '50 videos')]


class Refused(Exception):
    pass


def call(method, path, body=None):
    request = urllib.request.Request(API + path, method=method, data=None if body is None else json.dumps(body).encode(),
                                     headers={'Authorization': f'Bearer {KEY}', 'Content-Type': 'application/json',
                                              'User-Agent': 'store-setup'})
    for attempt in range(5):
        try:
            with urllib.request.urlopen(request, timeout=30) as r:
                return json.loads(r.read() or b'{}')
        except urllib.error.HTTPError as e:
            if e.code == 429 and attempt < 4:
                time.sleep(int(e.headers.get('Retry-After') or 10))
                continue
            try:
                why = json.loads(e.read()).get('message', '')
            except ValueError:
                why = ''
            raise Refused(f'{method} {path}: {e.code} {why}')


def every(path):
    items, after = [], ''
    while True:
        page = call('GET', f'{path}?limit=100{after}')
        items += page['items']
        if not page.get('next_page') or not page['items']:
            return items
        after = '&starting_after=' + page['items'][-1]['id']


def ensure(label, existing, match, path, body):
    for item in existing:
        if match(item):
            print(f'  have     {label}')
            return item
    item = call('POST', path, body)
    existing.append(item)
    print(f'  created  {label}')
    return item


def attach(path, body):
    try:
        call('POST', path, body)
    except Refused as e:
        if ' 409 ' not in str(e):  # already attached
            raise


def main():
    projects = every('/projects')
    if len(projects) > 1:
        for i, p in enumerate(projects, 1):
            print(f'  {i}. {p["name"]}')
        project = projects[int(input('Which project is LocalApex? ')) - 1]
    else:
        project = projects[0]
    P = f'/projects/{project["id"]}'
    print(f'Project: {project["name"]}\n\nApps')

    apps = every(f'{P}/apps')
    for kind, field in (('app_store', 'bundle_id'), ('play_store', 'package_name')):
        for a in apps:
            if a['type'] == kind and a.get(kind, {}).get(field) not in (None, BUNDLE):
                sys.exit(f'This project already has a different {kind} app ({a[kind][field]}). Is it the right project?')
    ios = ensure('App Store app', apps, lambda a: a['type'] == 'app_store', f'{P}/apps',
                 {'name': 'LocalApex (App Store)', 'type': 'app_store', 'app_store': {'bundle_id': BUNDLE}})
    play = ensure('Google Play app', apps, lambda a: a['type'] == 'play_store', f'{P}/apps',
                  {'name': 'LocalApex (Play Store)', 'type': 'play_store', 'play_store': {'package_name': BUNDLE}})

    print('\nProducts')
    products = every(f'{P}/products')

    def product(app, store_id, kind, name):
        return ensure(f'{store_id} ({app["type"]})', products,
                      lambda x: x['app_id'] == app['id'] and x['store_identifier'] == store_id,
                      f'{P}/products', {'store_identifier': store_id, 'app_id': app['id'], 'type': kind, 'display_name': name})

    plans = {(tier, period): (product(ios, f'localapex_{tier}_{period}', 'subscription', f'{name} {word}'),
                              product(play, f'localapex_{tier}:{period}', 'subscription', f'{name} {word}'))
             for tier, name in PLANS for period, word, _, _ in PERIODS}
    packs = {key: (product(ios, f'localapex_{key}', 'consumable', name), product(play, f'localapex_{key}', 'consumable', name))
             for key, name in PACKS}

    print('\nWhat each plan unlocks')
    entitlements, offerings = every(f'{P}/entitlements'), every(f'{P}/offerings')

    def offering(key, name):
        return ensure(f'offering {key}', offerings, lambda o: o['lookup_key'] == key, f'{P}/offerings',
                      {'lookup_key': key, 'display_name': name})

    def package(off, existing, key, name, position, pair):
        pkg = ensure(f'package {off["lookup_key"]} / {key}', existing, lambda p: p['lookup_key'] == key,
                     f'{P}/offerings/{off["id"]}/packages', {'lookup_key': key, 'display_name': name, 'position': position})
        attach(f'{P}/packages/{pkg["id"]}/actions/attach_products',
               {'products': [{'product_id': x['id'], 'eligibility_criteria': 'all'} for x in pair]})

    for tier, name in PLANS:
        key = f'localapex_{tier}'
        ent = ensure(f'entitlement {key}', entitlements, lambda e: e['lookup_key'] == key, f'{P}/entitlements',
                     {'lookup_key': key, 'display_name': name})
        attach(f'{P}/entitlements/{ent["id"]}/actions/attach_products',
               {'product_ids': [x['id'] for period, *_ in PERIODS for x in plans[tier, period]]})
        off = offering(key, f'{name} plan')
        existing = every(f'{P}/offerings/{off["id"]}/packages')
        for i, (period, word, rc, _) in enumerate(PERIODS, 1):
            package(off, existing, rc, word, i, plans[tier, period])

    off = offering('localapex_packs', 'Credit packs')
    existing = every(f'{P}/offerings/{off["id"]}/packages')
    for i, (key, name) in enumerate(PACKS, 1):
        package(off, existing, key, name, i, packs[key])

    print('\nServer')
    hooks = every(f'{P}/integrations/webhooks')
    if any(h['url'] == WEBHOOK for h in hooks):
        print('  have     webhook')
    else:
        password = secrets.token_urlsafe(32)
        # Saved before the webhook exists, so the password cannot be lost.
        out = HERE / 'server.env'
        out.touch(mode=0o600)
        out.write_text(f'REVENUECAT_WEBHOOK_AUTH={password}\n')
        call('POST', f'{P}/integrations/webhooks',
             {'name': 'LocalApex server', 'url': WEBHOOK, 'authorization_header': password})
        print(f'  created  webhook (its password is in {out})')

    keys = {}
    for app, name, prefix in ((ios, 'REVENUECAT_APPLE_KEY', 'appl_'), (play, 'REVENUECAT_GOOGLE_KEY', 'goog_')):
        found = [k['key'] for k in every(f'{P}/apps/{app["id"]}/public_api_keys') if k['key'].startswith(prefix)]
        if not found:
            sys.exit(f'RevenueCat gave no {prefix} key for {app["name"]}.')
        keys[name] = found[0]
    (HERE / 'store_keys.json').write_text(json.dumps(keys, indent=2) + '\n')
    print(f'  saved    app keys in {HERE / "store_keys.json"}')

    if '--push-to-apple' in sys.argv:
        print('\nApp Store Connect')
        jobs = [(plans[tier, period][0], {'store_information': {'duration': length, 'subscription_group_name': GROUP}})
                for tier, _ in reversed(PLANS) for period, _, _, length in PERIODS] + [(pair[0], None) for pair in packs.values()]
        for item, body in jobs:
            try:
                call('POST', f'{P}/products/{item["id"]}/create_in_store', body)
                print(f'  created  {item["store_identifier"]}')
            except Refused as e:
                print(f'  skipped  {item["store_identifier"]}: {e}')

    print('\nDone.')


if __name__ == '__main__':
    KEY = os.environ.get('REVENUECAT_V2_KEY') or getpass.getpass('RevenueCat secret key, V2 (hidden as you paste): ').strip()
    try:
        main()
    except Refused as e:
        sys.exit(f'\nRevenueCat refused: {e}')
