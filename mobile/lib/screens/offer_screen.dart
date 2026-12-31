/// The Premium offer, as the desktop app's pages/Offer.tsx (canvas "teklif sayfası" D): three boxes, Premium with its
/// monthly or yearly price picked inside it, lifetime and the free plan, one under the other on the phone, each
/// with what it gives. The line of the lock the page was opened from is marked in the Premium box. Every lock opens
/// it (data/plan.dart openPremium). The prices and the purchase come from Google Play (data/billing.dart), and while
/// Play has none of the products (no store, nothing set up) the prices say Soon and the buttons wait.
library;

import 'package:flutter/material.dart';
import 'package:in_app_purchase/in_app_purchase.dart' show ProductDetails;

import 'package:supabase_flutter/supabase_flutter.dart' show Supabase;

import '../data/billing.dart';
import '../data/messages.dart';
import '../l10n/strings.dart';
import '../state/app_controller.dart';
import '../theme/palette.dart';
import '../widgets/format.dart';

/// What the free plan gives, and what Premium adds, each line the key a lock opens the page with
const freeLines = ['history', 'discover', 'lists', 'releases', 'wrapped', 'alike', 'friends'];
const premiumLines = ['history', 'discover', 'lesser', 'lists', 'range', 'import', 'releases', 'wrapped', 'past',
    'alike', 'friends', 'layouts', 'ads'];
const lifetimeLines = ['all', 'renews', 'devices'];

class OfferScreen extends StatefulWidget {
  /// The line to mark, from the lock that opened the page
  final String? feature;

  const OfferScreen({super.key, this.feature});

  @override
  State<OfferScreen> createState() => _OfferScreenState();
}

class _OfferScreenState extends State<OfferScreen> {
  var _yearly = true;
  final _billing = Billing.instance;

  @override
  void initState() {
    super.initState();
    // Again on every opening: the trial may have been used since, or Play reached after a failed try
    _billing.result = null;
    _billing.load();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: _billing, builder: (context, _) => _page(context));

  Widget _page(BuildContext context) {
    final premium = AppScope.of(context).premium;
    final palette = Palette.of(context);
    final billing = _yearly ? 'yearly' : 'monthly';
    final store = _billing.state == BillingState.ready;
    final plan = _yearly ? _billing.yearly : _billing.monthly;
    final trial = _yearly && _billing.yearlyTrial;
    final lifetime = _billing.lifetime;
    VoidCallback? buy(ProductDetails? product) =>
        premium || product == null || _billing.busy ? null : () => _billing.buy(product);
    // Before Play answers the yearly plan is shown with its trial, as it is sold to an account that never had one
    final tryFree = _yearly && (trial || !store);
    final terms = _yearly && !tryFree ? 'yearly_paid' : billing;
    return Scaffold(
      appBar: AppBar(title: Text(context.t('premium.title'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          Text(context.t('offer.choose'),
              textAlign: TextAlign.center, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Text(premium ? context.t('offer.have') : context.t('offer.lead'),
              textAlign: TextAlign.center, style: TextStyle(color: palette.muted, height: 1.4)),
          const SizedBox(height: 28),
          _Box(
            premium: true,
            name: context.t('offer.premium.name'),
            about: context.t('offer.premium.about'),
            picker: _Billing(yearly: _yearly, onChanged: (yearly) => setState(() => _yearly = yearly)),
            price: plan == null ? context.t('offer.soon') : _billing.priceOf(plan),
            per: context.t('offer.per.$billing'),
            button: FilledButton(
              onPressed: buy(plan),
              child: Text(premium ? context.t('offer.current') : context.t(tryFree ? 'offer.try' : 'offer.subscribe')),
            ),
            heading: context.t('offer.and_more'),
            lines: [for (final line in premiumLines) (context.t('offer.premium.$line'), line == widget.feature)],
          ),
          const SizedBox(height: 18),
          _Box(
            name: context.t('offer.lifetime.name'),
            about: context.t('offer.lifetime.about'),
            price: lifetime == null ? context.t('offer.soon') : _billing.priceOf(lifetime),
            per: context.t('offer.once'),
            button: OutlinedButton(onPressed: buy(lifetime), child: Text(context.t('offer.lifetime.buy'))),
            lines: [for (final line in lifetimeLines) (context.t('offer.lifetime.$line'), false)],
          ),
          const SizedBox(height: 18),
          _Box(
            name: context.t('offer.free.name'),
            about: context.t('offer.free.about'),
            price: context.t('offer.free.price'),
            per: context.t('offer.free.always'),
            button: OutlinedButton(
                onPressed: null, child: Text(premium ? context.t('offer.free.name') : context.t('offer.current'))),
            lines: [for (final line in freeLines) (context.t('offer.free.$line'), false)],
            plain: true,
          ),
          const SizedBox(height: 18),
          const _Promo(),
          const SizedBox(height: 20),
          Text(context.t('offer.terms.$terms'),
              textAlign: TextAlign.center, style: TextStyle(color: palette.muted, fontSize: 12, height: 1.45)),
          const SizedBox(height: 4),
          if (_billing.state == BillingState.unavailable)
            Text(context.t('premium.soon'), textAlign: TextAlign.center, style: TextStyle(color: palette.muted, fontSize: 12)),
          if (_billing.busy || _billing.state == BillingState.loading)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Center(child: SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))),
            ),
          if (_billing.result case final result?)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                context.t('offer.${_resultKey[result]}'),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: result == BuyResult.failed || result == BuyResult.none ? palette.muted : palette.chart,
                ),
              ),
            ),
          Center(
            child: TextButton(
              onPressed: store && !_billing.busy ? _billing.restore : null,
              child: Text(context.t('offer.restore')),
            ),
          ),
        ],
      ),
    );
  }
}

const _resultKey = {
  BuyResult.pending: 'pending',
  BuyResult.bought: 'thanks',
  BuyResult.restored: 'restored',
  BuyResult.none: 'none',
  BuyResult.failed: 'failed',
};

/// One plan's box: its name and what it is for, the price, the button and what it gives
class _Box extends StatelessWidget {
  final bool premium;
  final String name;
  final String about;
  final Widget? picker;
  final String price;
  final String per;
  final Widget button;
  final String? heading;

  /// Each line with whether it is the one to mark
  final List<(String, bool)> lines;

  /// The free plan's lines, ticked in grey rather than green
  final bool plain;

  const _Box({
    this.premium = false,
    required this.name,
    required this.about,
    this.picker,
    required this.price,
    required this.per,
    required this.button,
    this.heading,
    required this.lines,
    this.plain = false,
  });

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final mark = Theme.of(context).colorScheme.primary;
    final box = Container(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 22),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        gradient: premium
            ? RadialGradient(
                center: Alignment.topCenter,
                radius: 1.1,
                colors: [Color.alphaBlend(palette.added.withValues(alpha: 0.14), Theme.of(context).cardColor), Theme.of(context).cardColor],
              )
            : null,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: premium ? palette.added : palette.border, width: premium ? 2 : 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Text(about, style: TextStyle(color: palette.muted, fontSize: 13, height: 1.4)),
          if (picker != null) ...[const SizedBox(height: 16), picker!],
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(price, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700)),
              const SizedBox(width: 6),
              Text(per, style: TextStyle(color: palette.muted)),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(height: 44, child: button),
          const SizedBox(height: 16),
          if (heading != null) ...[
            Padding(
              padding: const EdgeInsets.only(left: 8, bottom: 4),
              child: Text(heading!, style: TextStyle(color: palette.muted, fontSize: 12)),
            ),
          ],
          for (final (text, marked) in lines)
            Container(
              // Every line as wide as the marked one, so their ticks stand in one column
              margin: const EdgeInsets.symmetric(vertical: 2),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              decoration: marked
                  ? BoxDecoration(color: mark.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(10))
                  : null,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 1),
                    child: Icon(Icons.check, size: 16, color: plain ? palette.muted : palette.added),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(text,
                        style: TextStyle(fontSize: 13, height: 1.35, fontWeight: marked ? FontWeight.w600 : null)),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
    if (!premium) return box;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        box,
        Positioned(
          top: -12,
          left: 0,
          right: 0,
          child: Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
              decoration: BoxDecoration(color: palette.added, borderRadius: BorderRadius.circular(999)),
              child: Text(context.t('offer.recommended'),
                  style: const TextStyle(color: Color(0xFF0D1A10), fontSize: 12, fontWeight: FontWeight.w700)),
            ),
          ),
        ),
      ],
    );
  }
}

/// Monthly or yearly, inside the Premium box, the yearly one naming its trial under it
class _Billing extends StatelessWidget {
  final bool yearly;
  final ValueChanged<bool> onChanged;

  const _Billing({required this.yearly, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final muted = Palette.of(context).muted;
    Widget half(bool isYearly) {
      final selected = yearly == isYearly;
      return Expanded(
        child: Material(
          color: selected ? scheme.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
          child: InkWell(
            borderRadius: BorderRadius.circular(9),
            onTap: () => onChanged(isYearly),
            child: SizedBox(
              height: 46,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(context.t(isYearly ? 'offer.yearly' : 'offer.monthly'),
                      style: TextStyle(
                          color: selected ? scheme.onPrimary : muted, fontWeight: selected ? FontWeight.w600 : null)),
                  if (isYearly)
                    Text(context.t('offer.trial'),
                        style: TextStyle(color: selected ? scheme.onPrimary : muted, fontSize: 11)),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: scheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(12)),
      child: Row(children: [half(false), half(true)]),
    );
  }
}

/// "Have a code?": a promotion code from the admin panel (data/messages.dart redeemPromo), Premium at once for its
/// months, as the desktop app's Offer page
class _Promo extends StatefulWidget {
  const _Promo();

  @override
  State<_Promo> createState() => _PromoState();
}

class _PromoState extends State<_Promo> {
  final _code = TextEditingController();
  var _busy = false;
  String? _message;
  var _good = false;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _use() async {
    final controller = AppScope.read(context);
    final format = context.dateFormat('d MMMM y');
    if (Supabase.instance.client.auth.currentUser == null) {
      setState(() {
        _message = context.t('promo.login');
        _good = false;
      });
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    String text;
    var good = false;
    try {
      final result = await redeemPromo(_code.text);
      if (result.until case final until?) {
        await controller.syncPlan().catchError((_) {});
        good = true;
        text = mounted ? context.t('promo.done', {'date': format.format(until)}) : '';
      } else {
        text = mounted ? context.t('promo.${result.reason}') : '';
      }
    } catch (_) {
      text = mounted ? context.t('promo.failed') : '';
    }
    if (mounted) {
      setState(() {
        _busy = false;
        _message = text;
        _good = good;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(context.t('promo.title'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _code,
                  enabled: !_busy,
                  textCapitalization: TextCapitalization.characters,
                  autocorrect: false,
                  style: const TextStyle(fontFamily: 'monospace', letterSpacing: 1),
                  decoration: const InputDecoration(hintText: 'SONG-XXXX-XXXX', isDense: true, border: OutlineInputBorder()),
                  onSubmitted: (_) => _use(),
                ),
              ),
              const SizedBox(width: 10),
              FilledButton(onPressed: _busy ? null : _use, child: Text(context.t('promo.use'))),
            ],
          ),
          if (_message case final message?) ...[
            const SizedBox(height: 10),
            Text(message, style: TextStyle(fontWeight: FontWeight.w600, color: _good ? palette.chart : palette.muted)),
          ],
        ],
      ),
    );
  }
}
