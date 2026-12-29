import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/i18n.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import 'order_screen.dart';
import 'product_screen.dart';

/// «تقييماتي»: تقييمات العميل وحالتها ورد المتجر (GET account/reviews)
class MyReviewsScreen extends StatelessWidget {
  const MyReviewsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(tr('تقييماتي'))),
      body: AsyncLoader<List<Map<String, dynamic>>>(
        load: () async => toList((await Api.instance.get('account/reviews'))['reviews']),
        builder: (context, list, reload) => list.isEmpty
            ? EmptyState(
                icon: Icons.star_border_rounded,
                title: tr('لا توجد تقييمات بعد'),
                message: tr('بعد استلام طلبك تقدر تقيّم المنتجات من تفاصيل الطلب أو صفحة المنتج.'),
                color: const Color(0xFFF2A100),
              )
            : RefreshIndicator(
                color: AppColors.orange,
                onRefresh: reload,
                child: ListView.separated(
                  padding: _pad(context),
                  itemCount: list.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, i) => _ReviewCard(r: list[i]),
                ),
              ),
      ),
    );
  }
}

/// «أسئلتي»: أسئلة العميل عن المنتجات وإجابات المتجر (GET account/questions)
class MyQuestionsScreen extends StatelessWidget {
  const MyQuestionsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(tr('أسئلتي'))),
      body: AsyncLoader<List<Map<String, dynamic>>>(
        load: () async => toList((await Api.instance.get('account/questions'))['questions']),
        builder: (context, list, reload) => list.isEmpty
            ? EmptyState(
                icon: Icons.help_outline_rounded,
                title: tr('لا توجد أسئلة بعد'),
                message: tr('اسأل عن أي منتج من صفحته، وجواب المتجر يظهر هنا.'),
                color: const Color(0xFF2F6FED),
              )
            : RefreshIndicator(
                color: AppColors.orange,
                onRefresh: reload,
                child: ListView.separated(
                  padding: _pad(context),
                  itemCount: list.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, i) => _QuestionCard(q: list[i]),
                ),
              ),
      ),
    );
  }
}

EdgeInsets _pad(BuildContext context) => EdgeInsets.fromLTRB(
  wideSide(context, 720, 14),
  14,
  wideSide(context, 720, 14),
  24 + MediaQuery.paddingOf(context).bottom,
);

String _productName(Map<String, dynamic> p) {
  final en = toS(p['name_en']);
  return L.en && en.isNotEmpty ? en : toS(p['name']);
}

/// بطاقة: صورة المنتج واسمه (يفتح المنتج) + المحتوى
class _Card extends StatelessWidget {
  const _Card({required this.product, required this.badge, required this.badgeColor, required this.child});
  final Map<String, dynamic> product;
  final String badge;
  final Color badgeColor;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.card,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
          boxShadow: AppShadow.soft,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkWell(
              onTap: () => openProduct(context, toS(product['slug'])),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
                child: Row(
                  children: [
                    Container(
                      width: 54,
                      height: 54,
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: NetImage(toS(product['image']), decode: NetImage.card),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        _productName(product),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.text,
                          height: 1.35,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                      decoration: BoxDecoration(
                        color: badgeColor.withValues(alpha: AppColors.dark ? .22 : .12),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        badge,
                        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: badgeColor),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Divider(height: 1, color: AppColors.border),
            Padding(padding: const EdgeInsets.fromLTRB(14, 12, 14, 14), child: child),
          ],
        ),
      ),
    );
  }
}

/// صندوق رد المتجر
class _Reply extends StatelessWidget {
  const _Reply({required this.title, required this.text, this.at = ''});
  final String title;
  final String text;
  final String at;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(color: AppColors.soft, borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.storefront_rounded, size: 16, color: AppColors.orange),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: AppColors.text),
                ),
              ),
              if (at.isNotEmpty) Text(orderDate(at), style: TextStyle(fontSize: 11, color: AppColors.muted)),
            ],
          ),
          const SizedBox(height: 4),
          Text(text, style: TextStyle(fontSize: 13.5, color: AppColors.text, height: 1.5)),
        ],
      ),
    );
  }
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({required this.r});
  final Map<String, dynamic> r;

  @override
  Widget build(BuildContext context) {
    final status = toS(r['status']);
    final rating = toI(r['rating']).clamp(0, 5);
    final color = switch (status) {
      'approved' => const Color(0xFF12A150),
      'rejected' => AppColors.sale,
      _ => const Color(0xFFE77600),
    };
    final label = switch (status) {
      'approved' => tr('منشور'),
      'rejected' => tr('مرفوض'),
      _ => tr('بانتظار المراجعة'),
    };
    final reply = toS(r['reply']);
    final reason = toS(r['reject_reason']);
    final title = toS(r['title']);
    return _Card(
      product: toMap(r['product']),
      badge: label,
      badgeColor: color,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              for (var i = 1; i <= 5; i++)
                Icon(
                  i <= rating ? Icons.star_rounded : Icons.star_border_rounded,
                  size: 19,
                  color: i <= rating
                      ? const Color(0xFFFFA41C)
                      : (AppColors.dark ? const Color(0xFF3A434F) : const Color(0xFFD5D9D9)),
                ),
              const Spacer(),
              Text(orderDate(toS(r['created_at'])), style: TextStyle(fontSize: 11, color: AppColors.muted)),
            ],
          ),
          if (title.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              title,
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.text),
            ),
          ],
          const SizedBox(height: 4),
          Text(toS(r['body']), style: TextStyle(fontSize: 13.5, color: AppColors.text, height: 1.5)),
          if (status == 'pending') ...[
            const SizedBox(height: 8),
            Text(
              tr('يظهر تقييمك في صفحة المنتج بعد مراجعة المتجر.'),
              style: TextStyle(fontSize: 12, color: AppColors.muted),
            ),
          ],
          if (status == 'rejected' && reason.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(tr('سبب الرفض: {0}', [reason]), style: TextStyle(fontSize: 12.5, color: AppColors.sale)),
          ],
          if (reply.isNotEmpty) _Reply(title: tr('رد المتجر'), text: reply, at: toS(r['replied_at'])),
          if (status != 'rejected') ...[
            const SizedBox(height: 6),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton.icon(
                onPressed: () => openProduct(context, toS(toMap(r['product'])['slug']), writeReview: true),
                icon: const Icon(Icons.edit_outlined, size: 17),
                label: Text(tr('تعديل التقييم')),
                style: TextButton.styleFrom(foregroundColor: AppColors.link),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _QuestionCard extends StatelessWidget {
  const _QuestionCard({required this.q});
  final Map<String, dynamic> q;

  @override
  Widget build(BuildContext context) {
    final answer = toS(q['answer']);
    final hidden = toS(q['status']) == 'hidden' && answer.isEmpty;
    final color = answer.isNotEmpty ? const Color(0xFF12A150) : (hidden ? AppColors.muted : const Color(0xFFE77600));
    final label = answer.isNotEmpty ? tr('تمت الإجابة') : (hidden ? tr('لن يُنشر') : tr('بانتظار الإجابة'));
    return _Card(
      product: toMap(q['product']),
      badge: label,
      badgeColor: color,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tr('س:'),
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.orange),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  toS(q['question']),
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.text, height: 1.5),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(orderDate(toS(q['created_at'])), style: TextStyle(fontSize: 11, color: AppColors.muted)),
          if (answer.isNotEmpty)
            _Reply(title: tr('جواب المتجر'), text: answer, at: toS(q['answered_at']))
          else if (!hidden) ...[
            const SizedBox(height: 8),
            Text(tr('بنرد عليك بأسرع وقت، ويوصلك إشعار.'), style: TextStyle(fontSize: 12, color: AppColors.muted)),
          ],
        ],
      ),
    );
  }
}
