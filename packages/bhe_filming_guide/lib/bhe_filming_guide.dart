import 'package:bhe_l10n/bhe_l10n.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

const _guidePackage = 'bhe_filming_guide';
const _orange = Color(0xFFFF6B2C);
const _green = Color(0xFF3FB950);
const _red = Color(0xFFF85149);

Future<void> showDesktopFilmingGuide(BuildContext context) => showDialog<void>(
  context: context,
  builder: (context) => Dialog(
    key: const Key('filming-guide-dialog'),
    insetPadding: const EdgeInsets.all(24),
    constraints: const BoxConstraints(
      minWidth: 720,
      maxWidth: 1040,
      maxHeight: 760,
    ),
    child: const _GuideShell(mobile: false),
  ),
);

Future<void> showMobileFilmingGuide(BuildContext context, {bool? isIOS}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => FractionallySizedBox(
        heightFactor: .94,
        child: _GuideShell(
          mobile: true,
          isIOS: isIOS ?? defaultTargetPlatform == TargetPlatform.iOS,
        ),
      ),
    );

class _GuideShell extends StatelessWidget {
  const _GuideShell({required this.mobile, this.isIOS = false});
  final bool mobile;
  final bool isIOS;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isMobile = mobile;
    final iosGuide = mobile && isIOS;
    final tabs = <(String, Widget)>[
      if (!iosGuide) ('怎么看/调橙框与白框', const _BoxPage()),
      ('半场怎么架手机', const _HalfCourtPage()),
      ('全场 2 台手机怎么拍', _FullCourtPage(mobile: isMobile)),
      ('用啥球、光线与清晰度', const _BallPage()),
      ('从开拍到导出 4 步走', _StepsPage(iosGuide: iosGuide)),
    ];
    return RepaintBoundary(
      key: const Key('filming-guide-shot-root'),
      child: DefaultTabController(
        length: tabs.length,
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, isMobile ? 8 : 18, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      context.bheText('怎么拍更容易认准？'),
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  if (!isMobile)
                    IconButton(
                      tooltip: context.bheText('关闭'),
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              DecoratedBox(
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(color: colorScheme.outlineVariant),
                  ),
                ),
                child: TabBar(
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  labelColor: _orange,
                  indicatorColor: _orange,
                  tabs: [
                    for (final (label, _) in tabs)
                      Tab(text: context.bheText(label)),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: TabBarView(children: [for (final (_, page) in tabs) page]),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GuidePage extends StatelessWidget {
  const _GuidePage({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.only(bottom: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  );
}

class _Callout extends StatelessWidget {
  const _Callout();

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: _green.withValues(alpha: .09),
        border: Border.all(color: _green.withValues(alpha: .42)),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        context.bheText('一般用系统自动框好的默认框就行，位置大差不差不用自己重画；只有明显框歪或差太多时再拉一下。'),
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
          color: color.onSurface,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _GuideImage extends StatelessWidget {
  const _GuideImage(this.name, {this.ratio = 16 / 9});
  final String name;
  final double ratio;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 560),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: AspectRatio(
          aspectRatio: ratio,
          child: Image.asset(
            'assets/$name.jpg',
            package: _guidePackage,
            fit: BoxFit.cover,
          ),
        ),
      ),
    ),
  );
}

class _GuideCard extends StatelessWidget {
  const _GuideCard({
    required this.image,
    required this.title,
    required this.body,
    this.ok,
    this.ratio = 16 / 9,
  });
  final String image;
  final String title;
  final String body;
  final bool? ok;
  final double ratio;

  @override
  Widget build(BuildContext context) {
    final color = ok == null
        ? Theme.of(context).colorScheme.primary
        : ok!
        ? _green
        : _red;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _GuideImage(image, ratio: ratio),
            const SizedBox(height: 8),
            Text(
              '${ok == null
                  ? ''
                  : ok!
                  ? '✓ '
                  : '✗ '}${context.bheText(title)}',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                color: color,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              context.bheText(body),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _BoxPage extends StatelessWidget {
  const _BoxPage();

  @override
  Widget build(BuildContext context) => _GuidePage(
    children: [
      const _Callout(),
      Text(
        context.bheText('第一步：橙色框，跟住球从飞来、进筐到落下。'),
        style: Theme.of(context).textTheme.titleSmall,
      ),
      const SizedBox(height: 6),
      _ExampleGrid(
        entries: const [
          ('good', '这样框刚好', '框要比整块篮板宽一圈；上面高过篮板，下面低过网底，别框进地板和旁边的人。', true),
          ('too_big', '拉太大了', '别把半场、地板和两旁的人都框进去，旁边的动作会被误当成投篮。', false),
          ('too_small', '缩太小了', '别只框着篮圈；球飞进来或落出网时容易跑出框，可能漏掉进球。', false),
        ],
      ),
      const SizedBox(height: 10),
      Text(
        context.bheText('第二步：白色虚线框，只包住篮圈下面会晃的网。'),
        style: Theme.of(context).textTheme.titleSmall,
      ),
      const SizedBox(height: 6),
      _ExampleGrid(
        entries: const [
          ('net_good', '这样框刚好', '上沿对着篮圈，下沿比网底多留一点点，就能看清球有没有把网顶动。', true),
          ('net_too_big', '框太大了', '别把整块篮板和篮下的人也框进去，影子和反光会被当成网在动。', false),
          ('net_too_small', '框太小了', '别只框住网口，下面的网兜也要放进去，球擦网时才能看见。', false),
        ],
      ),
    ],
  );
}

class _ExampleGrid extends StatelessWidget {
  const _ExampleGrid({required this.entries});
  final List<(String, String, String, bool)> entries;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final cards = [
        for (final (image, title, body, ok) in entries)
          _GuideCard(
            image: image,
            title: title,
            body: body,
            ok: ok,
            ratio: 3 / 2,
          ),
      ];
      if (constraints.maxWidth < 620) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (index, card) in cards.indexed) ...[
              if (index > 0) const SizedBox(height: 8),
              card,
            ],
          ],
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var start = 0; start < cards.length; start += 3) ...[
            if (start > 0) const SizedBox(height: 8),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var index = start; index < start + 3; index++) ...[
                    if (index > start) const SizedBox(width: 8),
                    Expanded(
                      child: index < cards.length
                          ? cards[index]
                          : const SizedBox.shrink(),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      );
    },
  );
}

class _HalfCourtPage extends StatelessWidget {
  const _HalfCourtPage();
  @override
  Widget build(BuildContext context) => _GuidePage(
    children: [
      _GuideCard(
        image: 'guide-halfcourt-good',
        title: '最省心：架在边线外或 45° 侧前方，斜着对准篮筐',
        body:
            '手机架稳，镜头大约斜 30°～45°，高度尽量过肩；弧顶正中或两侧 45° 侧前方也一样好用，架稳过肩对准篮筐，避开篮板正后方和遮挡即可。这样能看见篮圈和网，也更容易看清是谁在投。',
      ),
      _GuideCard(
        image: 'guide-halfcourt-45',
        title: '45° 侧前方：斜着拍，篮圈和出手都看得见',
        body:
            '三脚架放在边线外，相对底线往篮筐斜约 45°，不是正对篮板、更不是篮板正后面。这个角度篮圈和投篮人的出手都能看见，比站在底线正中更容易认出是谁在投。',
      ),
      _GuideCard(
        image: 'guide-halfcourt-bad',
        title: '这几种摆法容易拍不清',
        body: '别站在篮板正后面，别对着太阳或刺眼的大灯，也别拿手机边走边拍；篮圈被挡、画面太暗或一直晃，都会影响识别。',
      ),
      _Tip('三脚架别放太远', '用普通 1× 镜头，把半场三分线到篮筐拍进去就够了。'),
      _Tip('避开隔壁场的篮筐', '镜头稍微往自己这边转，少拍进隔壁的篮筐和飞来的球。'),
    ],
  );
}

class _FullCourtPage extends StatelessWidget {
  const _FullCourtPage({this.mobile = false});
  final bool mobile;
  @override
  Widget build(BuildContext context) => _GuidePage(
    children: [
      _GuideCard(
        image: 'guide-fullcourt-dual',
        title: '打全场：两台手机各看一头，都架稳',
        body:
            '一台在左边线外斜着拍左篮筐，另一台在右边线外拍右篮筐。全程固定、不转镜头、不变焦；别让人拿着手机追着球跑，也别一台手机远拍全场。',
      ),
      _Tip(
        '不用同一秒开录',
        mobile
            ? '两边录完需在电脑端合入同一项目；左右篮筐位置不同，电脑端记得分别看一下各自的默认框。'
            : '两边录完一起选进同一个项目；左右篮筐位置不同，记得分别看一下各自的默认框。',
      ),
    ],
  );
}

class _BallPage extends StatelessWidget {
  const _BallPage();
  @override
  Widget build(BuildContext context) => _GuidePage(
    children: [
      _GuideCard(
        image: 'guide-ball-light',
        title: '亮橙色篮球、光线够亮，软件更容易认',
        body: '黑球、暗色花纹球，或迎着太阳拍时，球容易和背景混在一起。尽量选颜色鲜亮的球，手机顺着光拍。',
      ),
      _Tip('视频怎么设置？', '横屏选 1080p、30fps 及以上；手机支持的话可以用 60fps，画面更清楚。'),
      _Tip('不用特意开 4K', '4K 文件更大、分析也更慢；一般 1080p 就够用。'),
    ],
  );
}

class _StepsPage extends StatelessWidget {
  const _StepsPage({this.iosGuide = false});
  final bool iosGuide;
  @override
  Widget build(BuildContext context) {
    final steps = [
      ('架稳手机再开录', '半场用 1 台，全场用 2 台。横屏、1080p 30fps 及以上，开录后别再碰手机。'),
      ('中途自动分段没关系', '只要三脚架没挪，分出来的后续视频也能接着用，不用每段重画框。'),
      iosGuide
          ? ('传到电脑或本机标记', '手机端可直接标记进球并导出集锦；需要自动框选与本地分析时，可将视频传到电脑端处理。')
          : ('选好视频，看看自动框', '一般沿用系统的默认框就行；只在明显歪了或大小差很多时才拉一下，然后开始分析。'),
      ('挑好片段，导出集锦', '分析结束后检查进球片段，再按需要导出整场或自己的集锦。'),
    ];
    return _GuidePage(
      children: [
        for (final (index, step) in steps.indexed)
          Card(
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: _orange.withValues(alpha: .16),
                foregroundColor: _orange,
                child: Text('${index + 1}'),
              ),
              title: Text(context.bheText(step.$1)),
              subtitle: Text(context.bheText(step.$2)),
            ),
          ),
      ],
    );
  }
}

class _Tip extends StatelessWidget {
  const _Tip(this.title, this.body);
  final String title;
  final String body;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.bheText(title),
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 4),
          Text(
            context.bheText(body),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    ),
  );
}
