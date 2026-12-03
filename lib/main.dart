import 'dart:convert';
import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show Divider;
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_store_screenshot.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final screenshotTarget = await resolveAppStoreScreenshotScene();
  runApp(ShifudanApp(screenshotTarget: screenshotTarget));
}

class ShifudanApp extends StatefulWidget {
  const ShifudanApp({super.key, this.screenshotTarget, this.controllerFuture});

  final String? screenshotTarget;
  final Future<AppController>? controllerFuture;

  @override
  State<ShifudanApp> createState() => _ShifudanAppState();
}

class _ShifudanAppState extends State<ShifudanApp> {
  late final Future<AppController> _controllerFuture =
      widget.controllerFuture ??
      (widget.screenshotTarget == null
          ? AppController.load()
          : AppController.seededForTest());

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<AppController>(
      future: _controllerFuture,
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return CupertinoApp(
            debugShowCheckedModeBanner: false,
            home: CupertinoPageScaffold(
              backgroundColor: BrandPalette.canvas,
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: const [
                    CupertinoActivityIndicator(radius: 14),
                    SizedBox(height: 14),
                    Text(
                      '正在载入本地工单',
                      style: TextStyle(color: BrandPalette.muted, fontSize: 15),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        final controller = snapshot.data!;
        return AppScope(
          controller: controller,
          child: CupertinoApp(
            title: '师傅单',
            debugShowCheckedModeBanner: false,
            theme: CupertinoThemeData(
              brightness: Brightness.light,
              primaryColor: BrandPalette.brand,
              scaffoldBackgroundColor: BrandPalette.canvas,
              barBackgroundColor: BrandPalette.canvas.withValues(alpha: 0.94),
              textTheme: const CupertinoTextThemeData(
                navLargeTitleTextStyle: TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w700,
                  color: BrandPalette.ink,
                ),
                navTitleTextStyle: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: BrandPalette.ink,
                ),
                textStyle: TextStyle(
                  fontSize: 16,
                  height: 1.35,
                  color: BrandPalette.ink,
                ),
              ),
            ),
            home: _homeForScreenshotTarget(widget.screenshotTarget, controller),
          ),
        );
      },
    );
  }

  Widget _homeForScreenshotTarget(String? target, AppController controller) {
    switch (target) {
      case 'dashboard':
        return const DashboardPage();
      case 'workorders':
        return const WorkOrdersPage();
      case 'quotes':
        return const QuotesPage();
      case 'repair-history':
        return const RepairHistoryPage();
      case 'profile':
        return const ShifudanShell(initialTabIndex: 4);
      case 'payment-detail':
        return WorkOrderDetailPage(
          orderId: controller.findOrder('order-2') != null
              ? 'order-2'
              : controller.workOrders.first.id,
        );
      case 'photo-detail':
        return WorkOrderDetailPage(
          orderId: controller.findOrder('order-1') != null
              ? 'order-1'
              : controller.workOrders.first.id,
        );
      default:
        return const ShifudanShell();
    }
  }
}

class AppScope extends InheritedNotifier<AppController> {
  const AppScope({
    super.key,
    required AppController controller,
    required super.child,
  }) : super(notifier: controller);

  static AppController of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope not found in context');
    return scope!.notifier!;
  }
}

class ShifudanShell extends StatelessWidget {
  const ShifudanShell({super.key, this.initialTabIndex = 0});

  final int initialTabIndex;

  @override
  Widget build(BuildContext context) {
    final controller = CupertinoTabController(initialIndex: initialTabIndex);
    return CupertinoTabScaffold(
      controller: controller,
      backgroundColor: BrandPalette.canvas,
      tabBar: CupertinoTabBar(
        activeColor: BrandPalette.brand,
        inactiveColor: BrandPalette.muted,
        backgroundColor: BrandPalette.canvas.withValues(alpha: 0.97),
        items: const [
          BottomNavigationBarItem(
            icon: Icon(CupertinoIcons.house_fill),
            label: '首页',
          ),
          BottomNavigationBarItem(
            icon: Icon(CupertinoIcons.square_list_fill),
            label: '工单',
          ),
          BottomNavigationBarItem(
            icon: Icon(CupertinoIcons.doc_text_fill),
            label: '报价',
          ),
          BottomNavigationBarItem(
            icon: Icon(CupertinoIcons.person_2_fill),
            label: '客户',
          ),
          BottomNavigationBarItem(
            icon: Icon(CupertinoIcons.gear_alt_fill),
            label: '我的',
          ),
        ],
      ),
      tabBuilder: (context, index) {
        final page = switch (index) {
          0 => const DashboardPage(),
          1 => const WorkOrdersPage(),
          2 => const QuotesPage(),
          3 => const CustomersPage(),
          _ => const ProfilePage(),
        };
        return CupertinoTabView(builder: (context) => page);
      },
    );
  }
}

class ScreenshotLaunchConfig {
  static const _channel = MethodChannel('shifudan/launch');

  static Future<String?> load() async {
    final runtimeScene = Platform.environment['APP_STORE_SCREENSHOT_SCENE'];
    if (runtimeScene != null && runtimeScene.trim().isNotEmpty) {
      return runtimeScene.trim();
    }
    try {
      final target = await _channel.invokeMethod<String>('screenshotTarget');
      if (target == null || target.trim().isEmpty) {
        return null;
      }
      return target.trim();
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }
}

class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final stats = controller.dashboardStats;
    final todayOrders = controller.todayOrders;
    final dueOrders = controller.collectingOrders.take(2).toList();
    final repairs = controller.repairOrders.take(3).toList();

    return AppShellPage(
      title: '师傅单',
      subtitle: '报价工单、尾款和返修统一记在本机',
      trailing: const _OutlinePill(
        label: '本地优先',
        icon: CupertinoIcons.lock_shield_fill,
        color: BrandPalette.brand,
      ),
      children: [
        Container(
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF5B3218), Color(0xFFC86C2D)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(28),
          ),
          padding: const EdgeInsets.all(22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '今天 ${_formatMonthDay(controller.now)}',
                style: const TextStyle(
                  color: Color(0xFFF8E8D9),
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                '待上门 ${stats.todayVisits} 单\n尾款待收 ${stats.dueCollections} 笔',
                style: const TextStyle(
                  color: CupertinoColors.white,
                  fontSize: 30,
                  height: 1.08,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                '先盯今天的上门安排，再把待收尾款补录清楚，售后返修也能追得住。',
                style: TextStyle(
                  color: CupertinoColors.white.withValues(alpha: 0.84),
                  fontSize: 15,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 22),
              Row(
                children: [
                  Expanded(
                    child: _HeroMetric(
                      value: _formatCurrency(stats.todayReceivable),
                      label: '今日待收',
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _HeroMetric(
                      value: stats.pendingQuotes.toString(),
                      label: '待确认报价',
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        SurfacePanel(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
                child: Row(
                  children: [
                    Expanded(
                      child: _CompactMetric(
                        value: controller.workOrders.length.toString(),
                        label: '全部工单',
                        accent: BrandPalette.brand,
                      ),
                    ),
                    Expanded(
                      child: _CompactMetric(
                        value: stats.pendingVisits.toString(),
                        label: '待上门',
                        accent: BrandPalette.blue,
                      ),
                    ),
                    Expanded(
                      child: _CompactMetric(
                        value: repairs.length.toString(),
                        label: '返修跟进',
                        accent: BrandPalette.red,
                      ),
                    ),
                    Expanded(
                      child: _CompactMetric(
                        value: '${stats.collectionRate}%',
                        label: '收款完成',
                        accent: BrandPalette.green,
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, color: BrandPalette.line),
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: _QuickAction(
                        icon: CupertinoIcons.doc_text_fill,
                        label: '新建报价',
                        onTap: () => Navigator.of(context).push(
                          CupertinoPageRoute<void>(
                            builder: (_) => const QuoteEditorPage(),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: _QuickAction(
                        icon: CupertinoIcons.add_circled_solid,
                        label: '新建工单',
                        onTap: () => Navigator.of(context).push(
                          CupertinoPageRoute<void>(
                            builder: (_) => const WorkOrderEditorPage(),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: _QuickAction(
                        icon: CupertinoIcons.person_add_solid,
                        label: '新建客户',
                        onTap: () => Navigator.of(context).push(
                          CupertinoPageRoute<void>(
                            builder: (_) => const CustomerEditorPage(),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: _QuickAction(
                        icon: CupertinoIcons.archivebox_fill,
                        label: '备份数据',
                        onTap: () async {
                          await controller.copyBackupToClipboard();
                          if (context.mounted) {
                            await showCupertinoDialog<void>(
                              context: context,
                              builder: (context) => const CupertinoAlertDialog(
                                title: Text('已复制备份数据'),
                                content: Text('完整 JSON 已复制到剪贴板，可用于迁移或人工备份。'),
                              ),
                            );
                          }
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        const SectionHeading(title: '今日待办', detail: '先处理今天就要上门的单子'),
        const SizedBox(height: 10),
        SurfacePanel(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 8),
          child: Column(
            children: todayOrders.isEmpty
                ? const [EmptyState(label: '今天还没有排期，可以先录入新工单。')]
                : todayOrders
                      .map(
                        (order) => WorkOrderTile(
                          order: order,
                          onTap: () => Navigator.of(context).push(
                            CupertinoPageRoute<void>(
                              builder: (_) =>
                                  WorkOrderDetailPage(orderId: order.id),
                            ),
                          ),
                        ),
                      )
                      .toList(),
          ),
        ),
        const SizedBox(height: 24),
        const SectionHeading(title: '待收尾款', detail: '忙完现场就收，别把钱留在聊天记录里'),
        const SizedBox(height: 10),
        SurfacePanel(
          child: dueOrders.isEmpty
              ? const EmptyState(label: '当前没有待收尾款。')
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: dueOrders
                          .map(
                            (order) => Expanded(
                              child: Padding(
                                padding: EdgeInsets.only(
                                  right: order == dueOrders.last ? 0 : 10,
                                ),
                                child: _BalancePill(
                                  label:
                                      '${order.customerName} · ${order.service}',
                                  amount: _formatCurrency(order.dueAmount),
                                ),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      '今天合计待收 ${_formatCurrency(stats.todayReceivable)}',
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                        color: BrandPalette.ink,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      '建议上门前先确认支付方式，到场后直接补录定金和尾款。',
                      style: TextStyle(
                        fontSize: 14,
                        color: BrandPalette.muted,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
        ),
        const SizedBox(height: 24),
        const SectionHeading(title: '近期返修与保修', detail: '售后闭环比新单更影响口碑'),
        const SizedBox(height: 10),
        SurfacePanel(
          child: repairs.isEmpty
              ? const EmptyState(label: '当前没有返修跟进。')
              : Column(
                  children: repairs
                      .map(
                        (order) => RepairLine(
                          customer: order.customerName,
                          title: order.service,
                          status: order.status,
                          date: order.isRepair
                              ? '${_formatDate(order.visitAt)} 复查'
                              : '${_formatDate(order.warrantyUntil)} 保修到期',
                        ),
                      )
                      .toList(),
                ),
        ),
      ],
    );
  }
}

class WorkOrdersPage extends StatefulWidget {
  const WorkOrdersPage({super.key});

  @override
  State<WorkOrdersPage> createState() => _WorkOrdersPageState();
}

class _WorkOrdersPageState extends State<WorkOrdersPage> {
  String _query = '';
  String _filter = '全部';

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final orders = controller.filteredOrders(query: _query, status: _filter);
    const filters = ['全部', '待上门', '进行中', '待尾款', '返修中', '已完成'];

    return AppShellPage(
      title: '工单',
      subtitle: '客户、上门、收款和返修都在一条线上',
      trailing: CupertinoButton(
        padding: EdgeInsets.zero,
        onPressed: () => Navigator.of(context).push(
          CupertinoPageRoute<void>(builder: (_) => const WorkOrderEditorPage()),
        ),
        child: const Icon(CupertinoIcons.add, color: BrandPalette.brand),
      ),
      children: [
        CupertinoSearchTextField(
          placeholder: '搜客户名、地址或服务项目',
          backgroundColor: CupertinoColors.white,
          onChanged: (value) => setState(() => _query = value.trim()),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: filters
              .map(
                (label) => FilterChipPill(
                  label: label,
                  active: _filter == label,
                  onTap: () => setState(() => _filter = label),
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 24),
        const SectionHeading(title: '全部工单', detail: '最近上门和待收款优先排在前面'),
        const SizedBox(height: 10),
        SurfacePanel(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 8),
          child: Column(
            children: orders.isEmpty
                ? const [EmptyState(label: '没有匹配的工单。')]
                : orders
                      .map(
                        (order) => WorkOrderTile(
                          order: order,
                          onTap: () => Navigator.of(context).push(
                            CupertinoPageRoute<void>(
                              builder: (_) =>
                                  WorkOrderDetailPage(orderId: order.id),
                            ),
                          ),
                        ),
                      )
                      .toList(),
          ),
        ),
      ],
    );
  }
}

class QuotesPage extends StatelessWidget {
  const QuotesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final latest = controller.quotes.isEmpty ? null : controller.quotes.first;

    return AppShellPage(
      title: '报价',
      subtitle: '模板和草稿都能直接复用，现场改价不会乱',
      trailing: _OutlinePill(
        label: '草稿 ${controller.quotes.length}',
        icon: CupertinoIcons.square_stack_3d_up_fill,
        color: BrandPalette.blue,
      ),
      children: [
        if (latest != null)
          GestureDetector(
            onTap: () => Navigator.of(context).push(
              CupertinoPageRoute<void>(
                builder: (_) => QuoteDetailPage(quoteId: latest.id),
              ),
            ),
            child: QuoteSheetCard(quote: latest, expanded: false),
          )
        else
          const SurfacePanel(child: EmptyState(label: '还没有报价草稿，先新建一份。')),
        const SizedBox(height: 18),
        CupertinoButton.filled(
          onPressed: () => Navigator.of(context).push(
            CupertinoPageRoute<void>(builder: (_) => const QuoteEditorPage()),
          ),
          borderRadius: BorderRadius.circular(18),
          child: const Text('新建报价单'),
        ),
        const SizedBox(height: 24),
        const SectionHeading(title: '最近草稿', detail: '最近发过的报价，直接复用更快'),
        const SizedBox(height: 10),
        SurfacePanel(
          padding: const EdgeInsets.fromLTRB(18, 6, 18, 6),
          child: Column(
            children: controller.quotes.isEmpty
                ? const [EmptyState(label: '当前没有报价草稿。')]
                : controller.quotes
                      .map(
                        (quote) => QuoteDraftLine(
                          title:
                              '${quote.customerName} · ${quote.serviceTitle}',
                          summary:
                              '${quote.lines.length} 项 · 总价 ${_formatCurrency(quote.totalAmount)} · ${quote.status}',
                          onTap: () => Navigator.of(context).push(
                            CupertinoPageRoute<void>(
                              builder: (_) =>
                                  QuoteDetailPage(quoteId: quote.id),
                            ),
                          ),
                        ),
                      )
                      .toList(),
          ),
        ),
      ],
    );
  }
}

class CustomersPage extends StatefulWidget {
  const CustomersPage({super.key});

  @override
  State<CustomersPage> createState() => _CustomersPageState();
}

class _CustomersPageState extends State<CustomersPage> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final customers = controller.filteredCustomers(_query);

    return AppShellPage(
      title: '客户',
      subtitle: '老客户能回看，上次做过什么和收没收款都找得到',
      trailing: CupertinoButton(
        padding: EdgeInsets.zero,
        onPressed: () => Navigator.of(context).push(
          CupertinoPageRoute<void>(builder: (_) => const CustomerEditorPage()),
        ),
        child: const Icon(
          CupertinoIcons.person_add_solid,
          color: BrandPalette.brand,
        ),
      ),
      children: [
        CupertinoSearchTextField(
          placeholder: '搜姓名、电话或小区',
          backgroundColor: CupertinoColors.white,
          onChanged: (value) => setState(() => _query = value.trim()),
        ),
        const SizedBox(height: 18),
        SurfacePanel(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 8),
          child: Column(
            children: customers.isEmpty
                ? const [EmptyState(label: '没有匹配的客户。')]
                : customers
                      .map(
                        (customer) => CustomerTile(
                          customer: customer,
                          subtitle: controller.customerSummary(customer.id),
                          onTap: () => Navigator.of(context).push(
                            CupertinoPageRoute<void>(
                              builder: (_) =>
                                  CustomerDetailPage(customerId: customer.id),
                            ),
                          ),
                        ),
                      )
                      .toList(),
          ),
        ),
      ],
    );
  }
}

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final dataSize = utf8.encode(controller.exportJson()).length;

    return AppShellPage(
      title: '我的',
      subtitle: '本地数据、备份说明和上架所需基础信息',
      children: [
        SurfacePanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '当前设备数据',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: BrandPalette.ink,
                ),
              ),
              const SizedBox(height: 12),
              DetailPair(
                label: '客户数量',
                value: controller.customers.length.toString(),
                icon: CupertinoIcons.person_2_fill,
              ),
              DetailPair(
                label: '工单数量',
                value: controller.workOrders.length.toString(),
                icon: CupertinoIcons.square_list_fill,
              ),
              DetailPair(
                label: '报价草稿',
                value: controller.quotes.length.toString(),
                icon: CupertinoIcons.doc_text_fill,
              ),
              DetailPair(
                label: '备份体积',
                value: '${(dataSize / 1024).toStringAsFixed(1)} KB',
                icon: CupertinoIcons.archivebox_fill,
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        const SectionHeading(title: '数据与备份', detail: '默认保存在本机，支持复制 JSON 备份'),
        const SizedBox(height: 10),
        SurfacePanel(
          padding: const EdgeInsets.fromLTRB(18, 6, 18, 6),
          child: Column(
            children: [
              SettingsLine(
                icon: CupertinoIcons.lock_shield_fill,
                title: '本地数据说明',
                subtitle: '工单和客户默认保存在这台 iPhone 上',
                onTap: () => _showInfoDialog(
                  context,
                  title: '本地优先',
                  message: '当前版本把数据写入设备本地存储，不依赖账号也不要求联网。',
                ),
              ),
              const Divider(height: 1, color: BrandPalette.line),
              SettingsLine(
                icon: CupertinoIcons.doc_on_clipboard_fill,
                title: '复制备份数据',
                subtitle: '把完整 JSON 复制到剪贴板，方便迁移',
                onTap: () async {
                  await controller.copyBackupToClipboard();
                  if (context.mounted) {
                    await _showInfoDialog(
                      context,
                      title: '已复制备份数据',
                      message: '完整 JSON 已复制到剪贴板。',
                    );
                  }
                },
              ),
              const Divider(height: 1, color: BrandPalette.line),
              SettingsLine(
                icon: CupertinoIcons.arrow_counterclockwise_circle_fill,
                title: '恢复示例数据',
                subtitle: '清空当前数据并恢复首发示例内容',
                onTap: () async {
                  final confirm = await _confirmDialog(
                    context,
                    title: '恢复示例数据',
                    message: '当前本地数据会被替换，是否继续？',
                    isDestructive: true,
                  );
                  if (confirm == true) {
                    await controller.resetToSeed();
                  }
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        const SectionHeading(
          title: '上架信息',
          detail: '发布时仍需在 App Store Connect 补齐外部链接',
        ),
        const SizedBox(height: 10),
        const SurfacePanel(
          padding: EdgeInsets.fromLTRB(18, 6, 18, 6),
          child: Column(
            children: [
              SettingsLine(
                icon: CupertinoIcons.link,
                title: '隐私政策 URL',
                subtitle: '需要正式可访问地址后再提交审核',
              ),
              Divider(height: 1, color: BrandPalette.line),
              SettingsLine(
                icon: CupertinoIcons.link_circle_fill,
                title: '支持 URL',
                subtitle: '建议准备官网或帮助页地址',
              ),
              Divider(height: 1, color: BrandPalette.line),
              SettingsLine(
                icon: CupertinoIcons.check_mark_circled_solid,
                title: '当前 App 能力',
                subtitle: '本地录入、报价草稿、工单收款、返修跟进已可用',
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class WorkOrderDetailPage extends StatelessWidget {
  const WorkOrderDetailPage({super.key, required this.orderId});

  final String orderId;

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final order = controller.findOrder(orderId);
    if (order == null) {
      return const MissingEntityPage(title: '工单不存在');
    }

    return CupertinoPageScaffold(
      backgroundColor: BrandPalette.canvas,
      navigationBar: CupertinoNavigationBar(
        middle: const Text('工单详情'),
        trailing: CupertinoButton(
          padding: EdgeInsets.zero,
          onPressed: () => Navigator.of(context).push(
            CupertinoPageRoute<void>(
              builder: (_) => WorkOrderEditorPage(orderId: order.id),
            ),
          ),
          child: const Icon(CupertinoIcons.pencil, color: BrandPalette.brand),
        ),
      ),
      child: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: [
            SurfacePanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              order.customerName,
                              style: const TextStyle(
                                fontSize: 26,
                                fontWeight: FontWeight.w700,
                                color: BrandPalette.ink,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              order.service,
                              style: const TextStyle(
                                fontSize: 15,
                                color: BrandPalette.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      StatusPill(label: order.status, color: order.statusColor),
                    ],
                  ),
                  const SizedBox(height: 18),
                  DetailPair(
                    label: '服务地址',
                    value: order.address,
                    icon: CupertinoIcons.location_solid,
                  ),
                  DetailPair(
                    label: '上门时间',
                    value:
                        '${_formatDate(order.visitAt)} ${_formatTime(order.visitAt)}',
                    icon: CupertinoIcons.time_solid,
                  ),
                  DetailPair(
                    label: '报价金额',
                    value: _formatCurrency(order.totalAmount),
                    icon: CupertinoIcons.doc_text_fill,
                  ),
                  DetailPair(
                    label: '已收金额',
                    value: _formatCurrency(order.paidAmount),
                    icon: CupertinoIcons.money_dollar_circle_fill,
                  ),
                  DetailPair(
                    label: '待收金额',
                    value: _formatCurrency(order.dueAmount),
                    icon: CupertinoIcons.exclamationmark_circle_fill,
                  ),
                  DetailPair(
                    label: '保修截止',
                    value: _formatDate(order.warrantyUntil),
                    icon: CupertinoIcons.shield_lefthalf_fill,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: CupertinoButton.filled(
                    onPressed: () => Navigator.of(context).push(
                      CupertinoPageRoute<void>(
                        builder: (_) => RecordPaymentPage(orderId: order.id),
                      ),
                    ),
                    borderRadius: BorderRadius.circular(18),
                    child: const Text('记录收款'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: CupertinoButton(
                    color: BrandPalette.brand.withValues(alpha: 0.12),
                    onPressed: () =>
                        _showStatusSheet(context, controller, order),
                    borderRadius: BorderRadius.circular(18),
                    child: const Text(
                      '更新状态',
                      style: TextStyle(color: BrandPalette.brand),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            const SectionHeading(title: '现场记录', detail: '备注和完工说明统一收在一处'),
            const SizedBox(height: 10),
            SurfacePanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    order.note.isEmpty ? '暂未填写现场备注。' : order.note,
                    style: const TextStyle(
                      fontSize: 15,
                      color: BrandPalette.ink,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: const [
                      Expanded(
                        child: PhotoPlaceholder(
                          label: '照片位 01',
                          icon: CupertinoIcons.photo_fill_on_rectangle_fill,
                        ),
                      ),
                      SizedBox(width: 10),
                      Expanded(
                        child: PhotoPlaceholder(
                          label: '照片位 02',
                          icon: CupertinoIcons.camera_fill,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            const SectionHeading(title: '工单流程', detail: '从建档到收款，节点清楚才不容易漏'),
            const SizedBox(height: 10),
            SurfacePanel(
              padding: const EdgeInsets.fromLTRB(18, 6, 18, 6),
              child: Column(
                children: orderTimeline(order.status)
                    .map(
                      (item) => TimelineLine(
                        title: item.title,
                        subtitle: item.subtitle,
                        active: item.active,
                      ),
                    )
                    .toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showStatusSheet(
    BuildContext context,
    AppController controller,
    WorkOrderRecord order,
  ) async {
    final status = await chooseStatus(
      context,
      initialStatus: order.status,
      title: '更新工单状态',
    );
    if (status != null) {
      await controller.updateOrder(order.copyWith(status: status));
    }
  }
}

class QuoteDetailPage extends StatelessWidget {
  const QuoteDetailPage({super.key, required this.quoteId});

  final String quoteId;

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final quote = controller.findQuote(quoteId);
    if (quote == null) {
      return const MissingEntityPage(title: '报价不存在');
    }

    return CupertinoPageScaffold(
      backgroundColor: BrandPalette.canvas,
      navigationBar: CupertinoNavigationBar(
        middle: const Text('报价预览'),
        trailing: CupertinoButton(
          padding: EdgeInsets.zero,
          onPressed: () => Navigator.of(context).push(
            CupertinoPageRoute<void>(
              builder: (_) => QuoteEditorPage(quoteId: quote.id),
            ),
          ),
          child: const Icon(CupertinoIcons.pencil, color: BrandPalette.brand),
        ),
      ),
      child: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: [
            QuoteSheetCard(quote: quote, expanded: true),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: CupertinoButton.filled(
                    onPressed: () async {
                      final created = await controller.createOrderFromQuote(
                        quote,
                      );
                      if (context.mounted) {
                        Navigator.of(context).push(
                          CupertinoPageRoute<void>(
                            builder: (_) =>
                                WorkOrderDetailPage(orderId: created.id),
                          ),
                        );
                      }
                    },
                    borderRadius: BorderRadius.circular(18),
                    child: const Text('转为工单'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: CupertinoButton(
                    color: BrandPalette.blue.withValues(alpha: 0.12),
                    onPressed: () async {
                      await Clipboard.setData(
                        ClipboardData(text: quote.shareText),
                      );
                      if (context.mounted) {
                        await _showInfoDialog(
                          context,
                          title: '已复制报价文本',
                          message: '可直接粘贴到微信发给客户。',
                        );
                      }
                    },
                    borderRadius: BorderRadius.circular(18),
                    child: const Text(
                      '复制报价文本',
                      style: TextStyle(color: BrandPalette.blue),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            const SurfacePanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '发给客户前确认',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: BrandPalette.ink,
                    ),
                  ),
                  SizedBox(height: 12),
                  ChecklistLine(label: '项目名称是否口语化，客户看得懂'),
                  ChecklistLine(label: '定金、尾款和总价是否一致'),
                  ChecklistLine(label: '上门时间、地址和保修说明是否完整'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class CustomerDetailPage extends StatelessWidget {
  const CustomerDetailPage({super.key, required this.customerId});

  final String customerId;

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final customer = controller.findCustomer(customerId);
    if (customer == null) {
      return const MissingEntityPage(title: '客户不存在');
    }
    final history = controller.ordersForCustomer(customer.id);

    return CupertinoPageScaffold(
      backgroundColor: BrandPalette.canvas,
      navigationBar: CupertinoNavigationBar(
        middle: const Text('客户详情'),
        trailing: CupertinoButton(
          padding: EdgeInsets.zero,
          onPressed: () => Navigator.of(context).push(
            CupertinoPageRoute<void>(
              builder: (_) => CustomerEditorPage(customerId: customer.id),
            ),
          ),
          child: const Icon(CupertinoIcons.pencil, color: BrandPalette.brand),
        ),
      ),
      child: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: [
            SurfacePanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    customer.name,
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                      color: BrandPalette.ink,
                    ),
                  ),
                  const SizedBox(height: 10),
                  DetailPair(
                    label: '联系电话',
                    value: customer.phone.isEmpty ? '未填写' : customer.phone,
                    icon: CupertinoIcons.phone_fill,
                  ),
                  DetailPair(
                    label: '服务地址',
                    value: customer.address,
                    icon: CupertinoIcons.location_solid,
                  ),
                  DetailPair(
                    label: '客户标签',
                    value: customer.tag.isEmpty ? '未设置' : customer.tag,
                    icon: CupertinoIcons.tag_fill,
                  ),
                  if (customer.note.isNotEmpty)
                    DetailPair(
                      label: '备注',
                      value: customer.note,
                      icon: CupertinoIcons.chat_bubble_text_fill,
                    ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            CupertinoButton.filled(
              onPressed: () => Navigator.of(context).push(
                CupertinoPageRoute<void>(
                  builder: (_) =>
                      WorkOrderEditorPage(initialCustomerId: customer.id),
                ),
              ),
              borderRadius: BorderRadius.circular(18),
              child: const Text('给该客户新建工单'),
            ),
            const SizedBox(height: 24),
            const SectionHeading(title: '历史订单', detail: '回访老客户时，能迅速找到上次做过什么'),
            const SizedBox(height: 10),
            SurfacePanel(
              padding: const EdgeInsets.fromLTRB(18, 6, 18, 6),
              child: Column(
                children: history.isEmpty
                    ? const [EmptyState(label: '该客户还没有工单记录。')]
                    : history
                          .map(
                            (item) => HistoryLine(
                              title:
                                  '${_formatDate(item.visitAt)} ${item.service}',
                              subtitle:
                                  '${item.status} · 已收 ${_formatCurrency(item.paidAmount)} / 总价 ${_formatCurrency(item.totalAmount)}',
                              onTap: () => Navigator.of(context).push(
                                CupertinoPageRoute<void>(
                                  builder: (_) =>
                                      WorkOrderDetailPage(orderId: item.id),
                                ),
                              ),
                            ),
                          )
                          .toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class RepairHistoryPage extends StatelessWidget {
  const RepairHistoryPage({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final repairs = controller.repairOrders;
    final top = repairs.isEmpty ? null : repairs.first;

    return AppShellPage(
      title: '返修跟进',
      subtitle: '老客户问题有记录，回访和保修不靠脑子记',
      trailing: const _OutlinePill(
        label: '到期提醒',
        icon: CupertinoIcons.bell_fill,
        color: BrandPalette.red,
      ),
      children: [
        if (top != null)
          SurfacePanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            top.customerName,
                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w700,
                              color: BrandPalette.ink,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            top.address,
                            style: const TextStyle(
                              fontSize: 14,
                              color: BrandPalette.muted,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                    StatusPill(label: top.status, color: top.statusColor),
                  ],
                ),
                const SizedBox(height: 18),
                DetailPair(
                  label: '最近返修',
                  value: top.service,
                  icon: CupertinoIcons.refresh_circled_solid,
                ),
                DetailPair(
                  label: '回访节点',
                  value: '${_formatDate(top.visitAt)} 前处理',
                  icon: CupertinoIcons.time_solid,
                ),
                DetailPair(
                  label: '保修截止',
                  value: _formatDate(top.warrantyUntil),
                  icon: CupertinoIcons.shield_lefthalf_fill,
                ),
              ],
            ),
          )
        else
          const SurfacePanel(child: EmptyState(label: '当前没有返修工单。')),
        const SizedBox(height: 24),
        const SectionHeading(title: '返修记录', detail: '每次处理结果都能回看，避免重复解释'),
        const SizedBox(height: 10),
        SurfacePanel(
          padding: const EdgeInsets.fromLTRB(18, 6, 18, 6),
          child: Column(
            children: repairs.isEmpty
                ? const [EmptyState(label: '当前没有返修记录。')]
                : repairs
                      .map(
                        (item) => TimelineLine(
                          title: '${_formatDate(item.visitAt)} ${item.service}',
                          subtitle: item.note.isEmpty ? '已记录返修工单' : item.note,
                          active: item.status != '已完成',
                        ),
                      )
                      .toList(),
          ),
        ),
      ],
    );
  }
}

class CustomerEditorPage extends StatefulWidget {
  const CustomerEditorPage({super.key, this.customerId});

  final String? customerId;

  @override
  State<CustomerEditorPage> createState() => _CustomerEditorPageState();
}

class _CustomerEditorPageState extends State<CustomerEditorPage> {
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _addressController;
  late final TextEditingController _tagController;
  late final TextEditingController _noteController;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController();
    _phoneController = TextEditingController();
    _addressController = TextEditingController();
    _tagController = TextEditingController();
    _noteController = TextEditingController();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final controller = AppScope.of(context);
    final existing = widget.customerId == null
        ? null
        : controller.findCustomer(widget.customerId!);
    if (existing != null && _nameController.text.isEmpty) {
      _nameController.text = existing.name;
      _phoneController.text = existing.phone;
      _addressController.text = existing.address;
      _tagController.text = existing.tag;
      _noteController.text = existing.note;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _tagController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.customerId != null;

    return CupertinoPageScaffold(
      backgroundColor: BrandPalette.canvas,
      navigationBar: CupertinoNavigationBar(
        middle: Text(isEditing ? '编辑客户' : '新建客户'),
      ),
      child: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: [
            SurfacePanel(
              child: Column(
                children: [
                  FormFieldBlock(
                    label: '客户姓名',
                    child: CupertinoTextField(
                      controller: _nameController,
                      placeholder: '例如：李阿姨',
                    ),
                  ),
                  FormFieldBlock(
                    label: '手机号',
                    child: CupertinoTextField(
                      controller: _phoneController,
                      keyboardType: TextInputType.phone,
                      placeholder: '选填',
                    ),
                  ),
                  FormFieldBlock(
                    label: '服务地址',
                    child: CupertinoTextField(
                      controller: _addressController,
                      placeholder: '例如：徐汇区龙华西路 88 弄 1-1201',
                      maxLines: 2,
                    ),
                  ),
                  FormFieldBlock(
                    label: '客户标签',
                    child: CupertinoTextField(
                      controller: _tagController,
                      placeholder: '例如：老客户、待收尾款',
                    ),
                  ),
                  FormFieldBlock(
                    label: '备注',
                    child: CupertinoTextField(
                      controller: _noteController,
                      placeholder: '门牌、停车、开票等补充信息',
                      maxLines: 4,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            CupertinoButton.filled(
              onPressed: _save,
              borderRadius: BorderRadius.circular(18),
              child: Text(isEditing ? '保存客户' : '创建客户'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _save() async {
    final controller = AppScope.of(context);
    final name = _nameController.text.trim();
    final address = _addressController.text.trim();
    if (name.isEmpty || address.isEmpty) {
      await _showInfoDialog(context, title: '信息不完整', message: '客户姓名和服务地址必填。');
      return;
    }

    final existing = widget.customerId == null
        ? null
        : controller.findCustomer(widget.customerId!);
    final customer = CustomerRecord(
      id: existing?.id ?? controller.nextId('customer'),
      name: name,
      phone: _phoneController.text.trim(),
      address: address,
      tag: _tagController.text.trim(),
      note: _noteController.text.trim(),
      createdAt: existing?.createdAt ?? controller.now,
    );
    await controller.saveCustomer(customer);
    if (mounted) {
      Navigator.of(context).pop();
    }
  }
}

class WorkOrderEditorPage extends StatefulWidget {
  const WorkOrderEditorPage({super.key, this.orderId, this.initialCustomerId});

  final String? orderId;
  final String? initialCustomerId;

  @override
  State<WorkOrderEditorPage> createState() => _WorkOrderEditorPageState();
}

class _WorkOrderEditorPageState extends State<WorkOrderEditorPage> {
  late final TextEditingController _serviceController;
  late final TextEditingController _addressController;
  late final TextEditingController _totalController;
  late final TextEditingController _depositController;
  late final TextEditingController _paidController;
  late final TextEditingController _noteController;
  String? _customerId;
  String _status = orderStatuses[2];
  late DateTime _visitAt;
  late DateTime _warrantyUntil;
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    _serviceController = TextEditingController();
    _addressController = TextEditingController();
    _totalController = TextEditingController();
    _depositController = TextEditingController();
    _paidController = TextEditingController();
    _noteController = TextEditingController();
    _visitAt = DateTime.now().add(const Duration(hours: 2));
    _warrantyUntil = DateTime.now().add(const Duration(days: 90));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) {
      return;
    }
    _initialized = true;
    final controller = AppScope.of(context);
    final order = widget.orderId == null
        ? null
        : controller.findOrder(widget.orderId!);
    if (order != null) {
      _customerId = order.customerId;
      _status = order.status;
      _visitAt = order.visitAt;
      _warrantyUntil = order.warrantyUntil;
      _serviceController.text = order.service;
      _addressController.text = order.address;
      _totalController.text = _numberText(order.totalAmount);
      _depositController.text = _numberText(order.depositAmount);
      _paidController.text = _numberText(order.paidAmount);
      _noteController.text = order.note;
      return;
    }
    if (widget.initialCustomerId != null) {
      final customer = controller.findCustomer(widget.initialCustomerId!);
      _customerId = customer?.id;
      _addressController.text = customer?.address ?? '';
    }
  }

  @override
  void dispose() {
    _serviceController.dispose();
    _addressController.dispose();
    _totalController.dispose();
    _depositController.dispose();
    _paidController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final selectedCustomer = _customerId == null
        ? null
        : controller.findCustomer(_customerId!);
    final isEditing = widget.orderId != null;

    return CupertinoPageScaffold(
      backgroundColor: BrandPalette.canvas,
      navigationBar: CupertinoNavigationBar(
        middle: Text(isEditing ? '编辑工单' : '新建工单'),
      ),
      child: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: [
            SurfacePanel(
              child: Column(
                children: [
                  FormActionField(
                    label: '客户',
                    value: selectedCustomer?.name ?? '请选择客户',
                    onTap: () async {
                      final customer = await chooseCustomer(
                        context,
                        controller,
                      );
                      if (customer != null) {
                        setState(() {
                          _customerId = customer.id;
                          if (_addressController.text.trim().isEmpty) {
                            _addressController.text = customer.address;
                          }
                        });
                      }
                    },
                  ),
                  FormFieldBlock(
                    label: '服务项目',
                    child: CupertinoTextField(
                      controller: _serviceController,
                      placeholder: '例如：厨卫水管检修',
                    ),
                  ),
                  FormFieldBlock(
                    label: '服务地址',
                    child: CupertinoTextField(
                      controller: _addressController,
                      placeholder: '现场地址',
                      maxLines: 2,
                    ),
                  ),
                  FormActionField(
                    label: '工单状态',
                    value: _status,
                    onTap: () async {
                      final status = await chooseStatus(
                        context,
                        initialStatus: _status,
                        title: '选择工单状态',
                      );
                      if (status != null) {
                        setState(() => _status = status);
                      }
                    },
                  ),
                  FormActionField(
                    label: '上门时间',
                    value: '${_formatDate(_visitAt)} ${_formatTime(_visitAt)}',
                    onTap: () async {
                      final picked = await showDateTimePickerSheet(
                        context,
                        initial: _visitAt,
                        title: '选择上门时间',
                      );
                      if (picked != null) {
                        setState(() => _visitAt = picked);
                      }
                    },
                  ),
                  FormActionField(
                    label: '保修截止',
                    value: _formatDate(_warrantyUntil),
                    onTap: () async {
                      final picked = await showDateTimePickerSheet(
                        context,
                        initial: _warrantyUntil,
                        title: '选择保修截止日',
                        mode: CupertinoDatePickerMode.date,
                      );
                      if (picked != null) {
                        setState(() => _warrantyUntil = picked);
                      }
                    },
                  ),
                  FormFieldBlock(
                    label: '总价',
                    child: CupertinoTextField(
                      controller: _totalController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      placeholder: '0',
                    ),
                  ),
                  FormFieldBlock(
                    label: '定金',
                    child: CupertinoTextField(
                      controller: _depositController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      placeholder: '0',
                    ),
                  ),
                  FormFieldBlock(
                    label: '已收金额',
                    child: CupertinoTextField(
                      controller: _paidController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      placeholder: '0',
                    ),
                  ),
                  FormFieldBlock(
                    label: '现场备注',
                    child: CupertinoTextField(
                      controller: _noteController,
                      placeholder: '完工说明、配件补差价、停车门禁等',
                      maxLines: 4,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            CupertinoButton.filled(
              onPressed: _save,
              borderRadius: BorderRadius.circular(18),
              child: Text(isEditing ? '保存工单' : '创建工单'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _save() async {
    final controller = AppScope.of(context);
    final customer = _customerId == null
        ? null
        : controller.findCustomer(_customerId!);
    final service = _serviceController.text.trim();
    final address = _addressController.text.trim();
    if (customer == null || service.isEmpty || address.isEmpty) {
      await _showInfoDialog(
        context,
        title: '信息不完整',
        message: '客户、服务项目和服务地址必填。',
      );
      return;
    }

    final existing = widget.orderId == null
        ? null
        : controller.findOrder(widget.orderId!);
    final total = parseAmount(_totalController.text);
    final deposit = parseAmount(_depositController.text);
    final paid = parseAmount(_paidController.text);
    final order = WorkOrderRecord(
      id: existing?.id ?? controller.nextId('order'),
      customerId: customer.id,
      customerName: customer.name,
      service: service,
      address: address,
      visitAt: _visitAt,
      status: _status,
      totalAmount: total,
      depositAmount: deposit,
      paidAmount: paid,
      warrantyUntil: _warrantyUntil,
      note: _noteController.text.trim(),
      createdAt: existing?.createdAt ?? controller.now,
    );
    await controller.saveOrder(order);
    if (mounted) {
      Navigator.of(context).pop();
    }
  }
}

class QuoteEditorPage extends StatefulWidget {
  const QuoteEditorPage({super.key, this.quoteId});

  final String? quoteId;

  @override
  State<QuoteEditorPage> createState() => _QuoteEditorPageState();
}

class _QuoteEditorPageState extends State<QuoteEditorPage> {
  late final TextEditingController _serviceController;
  late final TextEditingController _depositController;
  late final TextEditingController _noteController;
  String? _customerId;
  String _status = quoteStatuses.first;
  final List<QuoteLineDraft> _lines = [];
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    _serviceController = TextEditingController();
    _depositController = TextEditingController();
    _noteController = TextEditingController();
    _lines.add(const QuoteLineDraft());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) {
      return;
    }
    _initialized = true;
    final controller = AppScope.of(context);
    final quote = widget.quoteId == null
        ? null
        : controller.findQuote(widget.quoteId!);
    if (quote == null) {
      return;
    }
    _customerId = quote.customerId;
    _status = quote.status;
    _serviceController.text = quote.serviceTitle;
    _depositController.text = _numberText(quote.depositAmount);
    _noteController.text = quote.note;
    _lines
      ..clear()
      ..addAll(
        quote.lines.map(
          (line) => QuoteLineDraft(
            title: line.title,
            quantity: _numberText(line.quantity),
            unitPrice: _numberText(line.unitPrice),
          ),
        ),
      );
  }

  @override
  void dispose() {
    _serviceController.dispose();
    _depositController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final selectedCustomer = _customerId == null
        ? null
        : controller.findCustomer(_customerId!);
    final totalAmount = _draftTotal;
    final tailAmount = _positiveAmount(
      totalAmount - parseAmount(_depositController.text),
    );
    final isEditing = widget.quoteId != null;

    return CupertinoPageScaffold(
      backgroundColor: BrandPalette.canvas,
      navigationBar: CupertinoNavigationBar(
        middle: Text(isEditing ? '编辑报价' : '新建报价'),
      ),
      child: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: [
            SurfacePanel(
              child: Column(
                children: [
                  FormActionField(
                    label: '客户',
                    value: selectedCustomer?.name ?? '请选择客户',
                    onTap: () async {
                      final customer = await chooseCustomer(
                        context,
                        controller,
                      );
                      if (customer != null) {
                        setState(() => _customerId = customer.id);
                      }
                    },
                  ),
                  FormFieldBlock(
                    label: '服务标题',
                    child: CupertinoTextField(
                      controller: _serviceController,
                      placeholder: '例如：空调拆旧装新',
                    ),
                  ),
                  FormActionField(
                    label: '报价状态',
                    value: _status,
                    onTap: () async {
                      final picked = await chooseSimpleOption(
                        context,
                        title: '选择报价状态',
                        options: quoteStatuses,
                        selected: _status,
                      );
                      if (picked != null) {
                        setState(() => _status = picked);
                      }
                    },
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Text(
                        '报价项',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: BrandPalette.muted,
                        ),
                      ),
                      const Spacer(),
                      CupertinoButton(
                        padding: EdgeInsets.zero,
                        onPressed: () =>
                            setState(() => _lines.add(const QuoteLineDraft())),
                        child: const Text('添加一项'),
                      ),
                    ],
                  ),
                  ...List.generate(_lines.length, (index) {
                    final line = _lines[index];
                    return QuoteLineEditor(
                      key: ValueKey('quote-line-$index'),
                      draft: line,
                      onChanged: (updated) => _lines[index] = updated,
                      onDelete: _lines.length == 1
                          ? null
                          : () => setState(() => _lines.removeAt(index)),
                    );
                  }),
                  FormFieldBlock(
                    label: '定金',
                    child: CupertinoTextField(
                      controller: _depositController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      placeholder: '0',
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  FormFieldBlock(
                    label: '备注',
                    child: CupertinoTextField(
                      controller: _noteController,
                      maxLines: 4,
                      placeholder: '例如：现场如发现额外配件问题，再按实际补差价',
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            SurfacePanel(
              child: Column(
                children: [
                  SummaryRow(label: '合计', value: _formatCurrency(totalAmount)),
                  const SizedBox(height: 8),
                  SummaryRow(
                    label: '定金',
                    value: _formatCurrency(
                      parseAmount(_depositController.text),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SummaryRow(label: '尾款', value: _formatCurrency(tailAmount)),
                ],
              ),
            ),
            const SizedBox(height: 18),
            CupertinoButton.filled(
              onPressed: _save,
              borderRadius: BorderRadius.circular(18),
              child: Text(isEditing ? '保存报价' : '创建报价'),
            ),
          ],
        ),
      ),
    );
  }

  double get _draftTotal => _lines.fold(0, (sum, line) => sum + line.total);

  Future<void> _save() async {
    final controller = AppScope.of(context);
    final customer = _customerId == null
        ? null
        : controller.findCustomer(_customerId!);
    final service = _serviceController.text.trim();
    final lines = _lines
        .where((line) => line.title.trim().isNotEmpty && line.quantityValue > 0)
        .map(
          (line) => QuoteLine(
            title: line.title.trim(),
            quantity: line.quantityValue,
            unitPrice: line.unitPriceValue,
          ),
        )
        .toList();
    if (customer == null || service.isEmpty || lines.isEmpty) {
      await _showInfoDialog(
        context,
        title: '信息不完整',
        message: '客户、服务标题和至少一条报价项必填。',
      );
      return;
    }

    final existing = widget.quoteId == null
        ? null
        : controller.findQuote(widget.quoteId!);
    final quote = QuoteDraft(
      id: existing?.id ?? controller.nextId('quote'),
      customerId: customer.id,
      customerName: customer.name,
      serviceTitle: service,
      status: _status,
      depositAmount: parseAmount(_depositController.text),
      note: _noteController.text.trim(),
      lines: lines,
      createdAt: existing?.createdAt ?? controller.now,
    );
    await controller.saveQuote(quote);
    if (mounted) {
      Navigator.of(context).pop();
    }
  }
}

class RecordPaymentPage extends StatefulWidget {
  const RecordPaymentPage({super.key, required this.orderId});

  final String orderId;

  @override
  State<RecordPaymentPage> createState() => _RecordPaymentPageState();
}

class _RecordPaymentPageState extends State<RecordPaymentPage> {
  late final TextEditingController _amountController;
  late final TextEditingController _methodController;
  late final TextEditingController _noteController;

  @override
  void initState() {
    super.initState();
    _amountController = TextEditingController();
    _methodController = TextEditingController(text: '微信');
    _noteController = TextEditingController();
  }

  @override
  void dispose() {
    _amountController.dispose();
    _methodController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final order = controller.findOrder(widget.orderId);
    if (order == null) {
      return const MissingEntityPage(title: '工单不存在');
    }

    return CupertinoPageScaffold(
      backgroundColor: BrandPalette.canvas,
      navigationBar: const CupertinoNavigationBar(middle: Text('记录收款')),
      child: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: [
            SurfacePanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${order.customerName} · ${order.service}',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: BrandPalette.ink,
                    ),
                  ),
                  const SizedBox(height: 12),
                  DetailPair(
                    label: '当前待收',
                    value: _formatCurrency(order.dueAmount),
                    icon: CupertinoIcons.exclamationmark_circle_fill,
                  ),
                  FormFieldBlock(
                    label: '本次收款',
                    child: CupertinoTextField(
                      controller: _amountController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      placeholder: '0',
                    ),
                  ),
                  FormFieldBlock(
                    label: '支付方式',
                    child: CupertinoTextField(
                      controller: _methodController,
                      placeholder: '微信 / 支付宝 / 现金',
                    ),
                  ),
                  FormFieldBlock(
                    label: '备注',
                    child: CupertinoTextField(
                      controller: _noteController,
                      maxLines: 3,
                      placeholder: '例如：现场补收尾款',
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            CupertinoButton.filled(
              onPressed: () async {
                final navigator = Navigator.of(context);
                final amount = parseAmount(_amountController.text);
                if (amount <= 0) {
                  await _showInfoDialog(
                    context,
                    title: '金额无效',
                    message: '请输入大于 0 的收款金额。',
                  );
                  return;
                }
                await controller.recordPayment(
                  orderId: order.id,
                  amount: amount,
                  method: _methodController.text.trim(),
                  note: _noteController.text.trim(),
                );
                if (!mounted) {
                  return;
                }
                navigator.pop();
              },
              borderRadius: BorderRadius.circular(18),
              child: const Text('保存收款记录'),
            ),
          ],
        ),
      ),
    );
  }
}

class AppShellPage extends StatelessWidget {
  const AppShellPage({
    super.key,
    required this.title,
    required this.children,
    this.subtitle,
    this.trailing,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      backgroundColor: BrandPalette.canvas,
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.w700,
                          color: BrandPalette.ink,
                          height: 1.05,
                        ),
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          subtitle!,
                          style: const TextStyle(
                            fontSize: 14,
                            color: BrandPalette.muted,
                            height: 1.45,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (trailing != null) ...[const SizedBox(width: 12), trailing!],
              ],
            ),
            const SizedBox(height: 22),
            ...children,
          ],
        ),
      ),
    );
  }
}

class MissingEntityPage extends StatelessWidget {
  const MissingEntityPage({super.key, required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      backgroundColor: BrandPalette.canvas,
      navigationBar: CupertinoNavigationBar(middle: Text(title)),
      child: const Center(
        child: Text('数据不存在或已删除', style: TextStyle(color: BrandPalette.muted)),
      ),
    );
  }
}

class SurfacePanel extends StatelessWidget {
  const SurfacePanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(18, 18, 18, 18),
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: CupertinoColors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: BrandPalette.line),
      ),
      padding: padding,
      child: child,
    );
  }
}

class SectionHeading extends StatelessWidget {
  const SectionHeading({super.key, required this.title, required this.detail});

  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: BrandPalette.ink,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          detail,
          style: const TextStyle(
            fontSize: 14,
            color: BrandPalette.muted,
            height: 1.45,
          ),
        ),
      ],
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 22),
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontSize: 14,
          color: BrandPalette.muted,
          height: 1.45,
        ),
      ),
    );
  }
}

class WorkOrderTile extends StatelessWidget {
  const WorkOrderTile({super.key, required this.order, required this.onTap});

  final WorkOrderRecord order;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return CupertinoButton(
      padding: const EdgeInsets.symmetric(vertical: 10),
      onPressed: onTap,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: BrandPalette.line)),
        ),
        child: Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: order.statusColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(order.icon, color: order.statusColor, size: 22),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            order.customerName,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                              color: BrandPalette.ink,
                            ),
                          ),
                        ),
                        StatusPill(
                          label: order.status,
                          color: order.statusColor,
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      order.service,
                      style: const TextStyle(
                        fontSize: 15,
                        color: BrandPalette.ink,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${_formatDate(order.visitAt)} ${_formatTime(order.visitAt)} · ${order.address}',
                      style: const TextStyle(
                        fontSize: 14,
                        color: BrandPalette.muted,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '总价 ${_formatCurrency(order.totalAmount)}   已收 ${_formatCurrency(order.paidAmount)}',
                      style: const TextStyle(
                        fontSize: 14,
                        color: BrandPalette.muted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(
                CupertinoIcons.chevron_forward,
                color: BrandPalette.quiet,
                size: 18,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class QuoteSheetCard extends StatelessWidget {
  const QuoteSheetCard({super.key, required this.quote, this.expanded = false});

  final QuoteDraft quote;
  final bool expanded;

  @override
  Widget build(BuildContext context) {
    return SurfacePanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '报价单预览',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: BrandPalette.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${quote.customerName} · ${quote.serviceTitle}',
                      style: const TextStyle(
                        fontSize: 14,
                        color: BrandPalette.muted,
                      ),
                    ),
                  ],
                ),
              ),
              _OutlinePill(
                label: quote.status,
                icon: CupertinoIcons.time_solid,
                color: BrandPalette.blue,
              ),
            ],
          ),
          const SizedBox(height: 18),
          const Divider(height: 1, color: BrandPalette.line),
          const SizedBox(height: 14),
          ...quote.lines.map(
            (line) => QuoteLineItem(
              title: line.title,
              quantity: _numberText(line.quantity),
              unitPrice: _formatCurrency(line.unitPrice),
            ),
          ),
          const Divider(height: 20, color: BrandPalette.line),
          SummaryRow(label: '合计', value: _formatCurrency(quote.totalAmount)),
          const SizedBox(height: 8),
          SummaryRow(label: '定金', value: _formatCurrency(quote.depositAmount)),
          const SizedBox(height: 8),
          SummaryRow(label: '尾款', value: _formatCurrency(quote.tailAmount)),
          if (expanded) ...[
            const SizedBox(height: 18),
            Container(
              decoration: BoxDecoration(
                color: BrandPalette.brand.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(18),
              ),
              padding: const EdgeInsets.all(14),
              child: Text(
                quote.note.isEmpty
                    ? '说明：如现场发现额外隐蔽问题，再按实际配件和工时补差价。'
                    : quote.note,
                style: const TextStyle(
                  fontSize: 14,
                  color: BrandPalette.ink,
                  height: 1.45,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class CustomerTile extends StatelessWidget {
  const CustomerTile({
    super.key,
    required this.customer,
    required this.subtitle,
    required this.onTap,
  });

  final CustomerRecord customer;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return CupertinoButton(
      padding: const EdgeInsets.symmetric(vertical: 10),
      onPressed: onTap,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: BrandPalette.line)),
        ),
        child: Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: BrandPalette.brand.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Center(
                  child: Text(
                    customer.name.substring(0, 1),
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: BrandPalette.brand,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      customer.name,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: BrandPalette.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      customer.address,
                      style: const TextStyle(
                        fontSize: 14,
                        color: BrandPalette.muted,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 14,
                        color: BrandPalette.muted,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                CupertinoIcons.chevron_forward,
                color: BrandPalette.quiet,
                size: 18,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class StatusPill extends StatelessWidget {
  const StatusPill({super.key, required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

class FilterChipPill extends StatelessWidget {
  const FilterChipPill({
    super.key,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: active ? BrandPalette.brand : CupertinoColors.white,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: active ? BrandPalette.brand : BrandPalette.line,
          ),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: active ? CupertinoColors.white : BrandPalette.ink,
          ),
        ),
      ),
    );
  }
}

class QuoteDraftLine extends StatelessWidget {
  const QuoteDraftLine({
    super.key,
    required this.title,
    required this.summary,
    required this.onTap,
  });

  final String title;
  final String summary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return CupertinoButton(
      padding: EdgeInsets.zero,
      onPressed: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: BrandPalette.blue.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(
                CupertinoIcons.doc_plaintext,
                color: BrandPalette.blue,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: BrandPalette.ink,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    summary,
                    style: const TextStyle(
                      fontSize: 14,
                      color: BrandPalette.muted,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class SettingsLine extends StatelessWidget {
  const SettingsLine({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final body = Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: BrandPalette.brand.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: BrandPalette.brand),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: BrandPalette.ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 14,
                    color: BrandPalette.muted,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          const Icon(
            CupertinoIcons.chevron_forward,
            color: BrandPalette.quiet,
            size: 18,
          ),
        ],
      ),
    );

    if (onTap == null) {
      return body;
    }
    return CupertinoButton(
      padding: EdgeInsets.zero,
      onPressed: onTap,
      child: body,
    );
  }
}

class DetailPair extends StatelessWidget {
  const DetailPair({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(icon, size: 17, color: BrandPalette.muted),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 13,
                    color: BrandPalette.muted,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 15,
                    color: BrandPalette.ink,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class PhotoPlaceholder extends StatelessWidget {
  const PhotoPlaceholder({super.key, required this.label, required this.icon});

  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 132,
      decoration: BoxDecoration(
        color: BrandPalette.canvas,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: BrandPalette.line),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: BrandPalette.quiet, size: 30),
          const SizedBox(height: 10),
          Text(
            label,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: BrandPalette.muted,
            ),
          ),
        ],
      ),
    );
  }
}

class TimelineLine extends StatelessWidget {
  const TimelineLine({
    super.key,
    required this.title,
    required this.subtitle,
    required this.active,
  });

  final String title;
  final String subtitle;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final color = active ? BrandPalette.brand : BrandPalette.quiet;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 20,
            height: 20,
            decoration: BoxDecoration(
              color: color.withValues(alpha: active ? 1 : 0.16),
              shape: BoxShape.circle,
            ),
            child: active
                ? const Icon(
                    CupertinoIcons.check_mark,
                    color: CupertinoColors.white,
                    size: 13,
                  )
                : null,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: BrandPalette.ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 14,
                    color: BrandPalette.muted,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class ChecklistLine extends StatelessWidget {
  const ChecklistLine({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 2),
            child: Icon(
              CupertinoIcons.check_mark_circled_solid,
              color: BrandPalette.green,
              size: 18,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 15,
                color: BrandPalette.ink,
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class QuoteLineItem extends StatelessWidget {
  const QuoteLineItem({
    super.key,
    required this.title,
    required this.quantity,
    required this.unitPrice,
  });

  final String title;
  final String quantity;
  final String unitPrice;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(fontSize: 15, color: BrandPalette.ink),
            ),
          ),
          Text(
            quantity,
            style: const TextStyle(fontSize: 15, color: BrandPalette.muted),
          ),
          const SizedBox(width: 18),
          Text(
            unitPrice,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: BrandPalette.ink,
            ),
          ),
        ],
      ),
    );
  }
}

class SummaryRow extends StatelessWidget {
  const SummaryRow({super.key, required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(fontSize: 15, color: BrandPalette.muted),
          ),
        ),
        Text(
          value,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: BrandPalette.ink,
          ),
        ),
      ],
    );
  }
}

class RepairLine extends StatelessWidget {
  const RepairLine({
    super.key,
    required this.customer,
    required this.title,
    required this.status,
    required this.date,
  });

  final String customer;
  final String title;
  final String status;
  final String date;

  @override
  Widget build(BuildContext context) {
    final isRepair = status == '返修中';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: (isRepair ? BrandPalette.red : BrandPalette.blue)
                  .withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              isRepair
                  ? CupertinoIcons.refresh_circled_solid
                  : CupertinoIcons.bell_fill,
              color: isRepair ? BrandPalette.red : BrandPalette.blue,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$customer · $title',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: BrandPalette.ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  date,
                  style: const TextStyle(
                    fontSize: 14,
                    color: BrandPalette.muted,
                  ),
                ),
              ],
            ),
          ),
          StatusPill(
            label: status,
            color: isRepair ? BrandPalette.red : BrandPalette.blue,
          ),
        ],
      ),
    );
  }
}

class HistoryLine extends StatelessWidget {
  const HistoryLine({
    super.key,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return CupertinoButton(
      padding: EdgeInsets.zero,
      onPressed: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 10,
              height: 10,
              margin: const EdgeInsets.only(top: 6),
              decoration: const BoxDecoration(
                color: BrandPalette.brand,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: BrandPalette.ink,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 14,
                      color: BrandPalette.muted,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class FormFieldBlock extends StatelessWidget {
  const FormFieldBlock({super.key, required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: BrandPalette.muted,
            ),
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}

class FormActionField extends StatelessWidget {
  const FormActionField({
    super.key,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return FormFieldBlock(
      label: label,
      child: CupertinoButton(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        color: CupertinoColors.white,
        borderRadius: BorderRadius.circular(14),
        onPressed: onTap,
        child: Row(
          children: [
            Expanded(
              child: Text(
                value,
                style: const TextStyle(color: BrandPalette.ink),
              ),
            ),
            const Icon(
              CupertinoIcons.chevron_down,
              size: 16,
              color: BrandPalette.quiet,
            ),
          ],
        ),
      ),
    );
  }
}

class QuoteLineEditor extends StatefulWidget {
  const QuoteLineEditor({
    super.key,
    required this.draft,
    required this.onChanged,
    this.onDelete,
  });

  final QuoteLineDraft draft;
  final ValueChanged<QuoteLineDraft> onChanged;
  final VoidCallback? onDelete;

  @override
  State<QuoteLineEditor> createState() => _QuoteLineEditorState();
}

class _QuoteLineEditorState extends State<QuoteLineEditor> {
  late final TextEditingController _titleController;
  late final TextEditingController _quantityController;
  late final TextEditingController _unitPriceController;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.draft.title);
    _quantityController = TextEditingController(text: widget.draft.quantity);
    _unitPriceController = TextEditingController(text: widget.draft.unitPrice);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _quantityController.dispose();
    _unitPriceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: BrandPalette.canvas,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          CupertinoTextField(
            controller: _titleController,
            placeholder: '项目名称',
            onChanged: (_) => _emit(),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: CupertinoTextField(
                  controller: _quantityController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  placeholder: '数量',
                  onChanged: (_) => _emit(),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: CupertinoTextField(
                  controller: _unitPriceController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  placeholder: '单价',
                  onChanged: (_) => _emit(),
                ),
              ),
              if (widget.onDelete != null) ...[
                const SizedBox(width: 10),
                CupertinoButton(
                  padding: const EdgeInsets.all(10),
                  color: BrandPalette.red.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                  onPressed: widget.onDelete,
                  child: const Icon(
                    CupertinoIcons.delete,
                    color: BrandPalette.red,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  void _emit() {
    widget.onChanged(
      QuoteLineDraft(
        title: _titleController.text,
        quantity: _quantityController.text,
        unitPrice: _unitPriceController.text,
      ),
    );
  }
}

class _OutlinePill extends StatelessWidget {
  const _OutlinePill({
    required this.label,
    required this.icon,
    required this.color,
  });

  final String label;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.14)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroMetric extends StatelessWidget {
  const _HeroMetric({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: CupertinoColors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(18),
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: const TextStyle(
              color: CupertinoColors.white,
              fontSize: 22,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              color: CupertinoColors.white.withValues(alpha: 0.72),
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _CompactMetric extends StatelessWidget {
  const _CompactMetric({
    required this.value,
    required this.label,
    required this.accent,
  });

  final String value;
  final String label;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: accent,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 12,
            color: BrandPalette.muted,
            height: 1.35,
          ),
        ),
      ],
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return CupertinoButton(
      padding: const EdgeInsets.symmetric(vertical: 8),
      onPressed: onTap,
      child: Column(
        children: [
          Icon(icon, color: BrandPalette.brand, size: 22),
          const SizedBox(height: 8),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 12,
              color: BrandPalette.muted,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }
}

class _BalancePill extends StatelessWidget {
  const _BalancePill({required this.label, required this.amount});

  final String label;
  final String amount;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: BrandPalette.canvas,
        borderRadius: BorderRadius.circular(18),
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 13,
              color: BrandPalette.muted,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            amount,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: BrandPalette.ink,
            ),
          ),
        ],
      ),
    );
  }
}

class DashboardStats {
  const DashboardStats({
    required this.todayVisits,
    required this.pendingVisits,
    required this.dueCollections,
    required this.todayReceivable,
    required this.pendingQuotes,
    required this.collectionRate,
  });

  final int todayVisits;
  final int pendingVisits;
  final int dueCollections;
  final double todayReceivable;
  final int pendingQuotes;
  final int collectionRate;
}

class AppController extends ChangeNotifier {
  AppController._(this._repository, this._data);

  final AppRepository _repository;
  AppData _data;

  static Future<AppController> load() async {
    final repository = await AppRepository.open();
    final data = await repository.load() ?? AppData.seed();
    return AppController._(repository, data);
  }

  static Future<AppController> seededForTest() async {
    return AppController._(AppRepository.memory(), AppData.seed());
  }

  DateTime get now => DateTime.now();
  List<CustomerRecord> get customers => _data.sortedCustomers;
  List<WorkOrderRecord> get workOrders => _data.sortedOrders;
  List<QuoteDraft> get quotes => _data.sortedQuotes;

  List<WorkOrderRecord> get todayOrders {
    final today = _dateOnly(now);
    return workOrders
        .where((order) => _dateOnly(order.visitAt) == today)
        .toList();
  }

  List<WorkOrderRecord> get collectingOrders => workOrders
      .where(
        (order) => order.dueAmount > 0 && {'待尾款', '进行中'}.contains(order.status),
      )
      .toList();

  List<WorkOrderRecord> get repairOrders =>
      workOrders.where((order) => order.status == '返修中').toList();

  DashboardStats get dashboardStats {
    final totalReceivable = collectingOrders.fold<double>(
      0,
      (sum, order) => sum + order.dueAmount,
    );
    final totalAmount = workOrders.fold<double>(
      0,
      (sum, order) => sum + order.totalAmount,
    );
    final totalPaid = workOrders.fold<double>(
      0,
      (sum, order) => sum + order.paidAmount,
    );
    final rate = totalAmount <= 0
        ? 100
        : ((totalPaid / totalAmount) * 100).round();

    return DashboardStats(
      todayVisits: todayOrders.length,
      pendingVisits: workOrders.where((order) => order.status == '待上门').length,
      dueCollections: collectingOrders.length,
      todayReceivable: totalReceivable,
      pendingQuotes: quotes.where((quote) => quote.status != '已确认').length,
      collectionRate: rate.clamp(0, 100).toInt(),
    );
  }

  List<WorkOrderRecord> filteredOrders({
    required String query,
    required String status,
  }) {
    final normalized = query.trim().toLowerCase();
    return workOrders.where((order) {
      final matchesStatus = status == '全部' || order.status == status;
      final haystack = '${order.customerName} ${order.service} ${order.address}'
          .toLowerCase();
      final matchesQuery = normalized.isEmpty || haystack.contains(normalized);
      return matchesStatus && matchesQuery;
    }).toList();
  }

  List<CustomerRecord> filteredCustomers(String query) {
    final normalized = query.trim().toLowerCase();
    return customers.where((customer) {
      final haystack =
          '${customer.name} ${customer.phone} ${customer.address} ${customer.tag}'
              .toLowerCase();
      return normalized.isEmpty || haystack.contains(normalized);
    }).toList();
  }

  String customerSummary(String customerId) {
    final orders = ordersForCustomer(customerId);
    if (orders.isEmpty) {
      return '还没有工单记录';
    }
    final latest = orders.first;
    return '${latest.status} · 最近 ${latest.service}';
  }

  List<WorkOrderRecord> ordersForCustomer(String customerId) =>
      workOrders.where((order) => order.customerId == customerId).toList()
        ..sort((a, b) => b.visitAt.compareTo(a.visitAt));

  CustomerRecord? findCustomer(String id) {
    for (final customer in _data.customers) {
      if (customer.id == id) {
        return customer;
      }
    }
    return null;
  }

  WorkOrderRecord? findOrder(String id) {
    for (final order in _data.workOrders) {
      if (order.id == id) {
        return order;
      }
    }
    return null;
  }

  QuoteDraft? findQuote(String id) {
    for (final quote in _data.quotes) {
      if (quote.id == id) {
        return quote;
      }
    }
    return null;
  }

  String nextId(String prefix) =>
      '$prefix-${DateTime.now().microsecondsSinceEpoch}';

  String exportJson() =>
      const JsonEncoder.withIndent('  ').convert(_data.toJson());

  Future<void> copyBackupToClipboard() async {
    await Clipboard.setData(ClipboardData(text: exportJson()));
  }

  Future<void> saveCustomer(CustomerRecord customer) async {
    final customers = [..._data.customers];
    final index = customers.indexWhere((item) => item.id == customer.id);
    if (index == -1) {
      customers.add(customer);
    } else {
      customers[index] = customer;
    }
    await _commit(_data.copyWith(customers: customers));
  }

  Future<void> saveOrder(WorkOrderRecord order) async {
    final orders = [..._data.workOrders];
    final index = orders.indexWhere((item) => item.id == order.id);
    if (index == -1) {
      orders.add(order);
    } else {
      orders[index] = order;
    }
    await _commit(_data.copyWith(workOrders: orders));
  }

  Future<void> updateOrder(WorkOrderRecord order) => saveOrder(order);

  Future<void> saveQuote(QuoteDraft quote) async {
    final quotes = [..._data.quotes];
    final index = quotes.indexWhere((item) => item.id == quote.id);
    if (index == -1) {
      quotes.add(quote);
    } else {
      quotes[index] = quote;
    }
    await _commit(_data.copyWith(quotes: quotes));
  }

  Future<WorkOrderRecord> createOrderFromQuote(QuoteDraft quote) async {
    final customer = findCustomer(quote.customerId);
    final order = WorkOrderRecord(
      id: nextId('order'),
      customerId: quote.customerId,
      customerName: quote.customerName,
      service: quote.serviceTitle,
      address: customer?.address ?? '',
      visitAt: now.add(const Duration(days: 1)),
      status: '待上门',
      totalAmount: quote.totalAmount,
      depositAmount: quote.depositAmount,
      paidAmount: quote.depositAmount,
      warrantyUntil: now.add(const Duration(days: 90)),
      note: quote.note,
      createdAt: now,
    );
    await saveOrder(order);
    await saveQuote(quote.copyWith(status: '已确认'));
    return order;
  }

  Future<void> recordPayment({
    required String orderId,
    required double amount,
    required String method,
    required String note,
  }) async {
    final order = findOrder(orderId);
    if (order == null) {
      return;
    }
    final updatedNote = [
      if (order.note.trim().isNotEmpty) order.note.trim(),
      '收款 ${_formatCurrency(amount)} ${method.isEmpty ? '' : '· $method'}${note.isEmpty ? '' : ' · $note'}',
    ].join('\n');
    final paidAmount = order.paidAmount + amount;
    final nextStatus = paidAmount >= order.totalAmount
        ? '已完成'
        : order.status == '待上门'
        ? '进行中'
        : '待尾款';
    await saveOrder(
      order.copyWith(
        paidAmount: paidAmount,
        status: nextStatus,
        note: updatedNote,
      ),
    );
  }

  Future<void> resetToSeed() async {
    await _commit(AppData.seed());
  }

  Future<void> _commit(AppData data) async {
    _data = data;
    notifyListeners();
    await _repository.save(data);
  }
}

class AppRepository {
  AppRepository._(this._prefs);

  static const _storageKey = 'shifudan.app_data.v1';
  final SharedPreferences? _prefs;

  static Future<AppRepository> open() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return AppRepository._(prefs);
    } catch (_) {
      return AppRepository._(null);
    }
  }

  factory AppRepository.memory() => AppRepository._(null);

  Future<AppData?> load() async {
    final raw = _prefs?.getString(_storageKey);
    if (raw == null || raw.isEmpty) {
      return null;
    }
    try {
      return AppData.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return AppData.seed();
    }
  }

  Future<void> save(AppData data) async {
    await _prefs?.setString(_storageKey, jsonEncode(data.toJson()));
  }
}

class AppData {
  const AppData({
    required this.customers,
    required this.workOrders,
    required this.quotes,
  });

  final List<CustomerRecord> customers;
  final List<WorkOrderRecord> workOrders;
  final List<QuoteDraft> quotes;

  List<CustomerRecord> get sortedCustomers =>
      [...customers]..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  List<WorkOrderRecord> get sortedOrders =>
      [...workOrders]..sort((a, b) => a.visitAt.compareTo(b.visitAt));

  List<QuoteDraft> get sortedQuotes =>
      [...quotes]..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  AppData copyWith({
    List<CustomerRecord>? customers,
    List<WorkOrderRecord>? workOrders,
    List<QuoteDraft>? quotes,
  }) {
    return AppData(
      customers: customers ?? this.customers,
      workOrders: workOrders ?? this.workOrders,
      quotes: quotes ?? this.quotes,
    );
  }

  Map<String, dynamic> toJson() => {
    'customers': customers.map((item) => item.toJson()).toList(),
    'workOrders': workOrders.map((item) => item.toJson()).toList(),
    'quotes': quotes.map((item) => item.toJson()).toList(),
  };

  factory AppData.fromJson(Map<String, dynamic> json) {
    return AppData(
      customers: (json['customers'] as List<dynamic>? ?? [])
          .map((item) => CustomerRecord.fromJson(item as Map<String, dynamic>))
          .toList(),
      workOrders: (json['workOrders'] as List<dynamic>? ?? [])
          .map((item) => WorkOrderRecord.fromJson(item as Map<String, dynamic>))
          .toList(),
      quotes: (json['quotes'] as List<dynamic>? ?? [])
          .map((item) => QuoteDraft.fromJson(item as Map<String, dynamic>))
          .toList(),
    );
  }

  factory AppData.seed() {
    final createdAt = DateTime(2026, 5, 15, 8);
    const customer1Id = 'customer-zhang';
    const customer2Id = 'customer-li';
    const customer3Id = 'customer-gu';

    return AppData(
      customers: [
        CustomerRecord(
          id: customer1Id,
          name: '张建国',
          phone: '13800001866',
          address: '静安区共和新路 188 号 3-502',
          tag: '老客户',
          note: '两台挂机安装，停车位紧张。',
          createdAt: createdAt,
        ),
        CustomerRecord(
          id: customer2Id,
          name: '李阿姨',
          phone: '13955552201',
          address: '徐汇区龙华西路 88 弄 1-1201',
          tag: '待收尾款',
          note: '厨房水路老化，先检修后再补拍配件。',
          createdAt: createdAt.subtract(const Duration(days: 1)),
        ),
        CustomerRecord(
          id: customer3Id,
          name: '顾女士',
          phone: '13688881608',
          address: '长宁区天山路 1090 弄 6-1102',
          tag: '返修提醒',
          note: '保修期内回访。',
          createdAt: createdAt.subtract(const Duration(days: 3)),
        ),
      ],
      workOrders: [
        WorkOrderRecord(
          id: 'order-1',
          customerId: customer1Id,
          customerName: '张建国',
          service: '空调拆旧装新',
          address: '静安区共和新路 188 号 3-502',
          visitAt: DateTime(2026, 5, 15, 9, 30),
          status: '待上门',
          totalAmount: 1280,
          depositAmount: 500,
          paidAmount: 500,
          warrantyUntil: DateTime(2026, 8, 14),
          note: '两台挂机旧机拆除后装新，客户要求下午前收尾。',
          createdAt: createdAt,
        ),
        WorkOrderRecord(
          id: 'order-2',
          customerId: customer2Id,
          customerName: '李阿姨',
          service: '厨卫水管检修',
          address: '徐汇区龙华西路 88 弄 1-1201',
          visitAt: DateTime(2026, 5, 15, 13),
          status: '待尾款',
          totalAmount: 760,
          depositAmount: 380,
          paidAmount: 380,
          warrantyUntil: DateTime(2026, 8, 12),
          note: '厨房软管和阀门老化，现场更换后做 30 分钟试水。',
          createdAt: createdAt,
        ),
        WorkOrderRecord(
          id: 'order-3',
          customerId: customer1Id,
          customerName: '星河装饰',
          service: '阳台灯带安装',
          address: '浦东新区锦绣路 560 弄 9-901',
          visitAt: DateTime(2026, 5, 15, 16, 30),
          status: '进行中',
          totalAmount: 1460,
          depositAmount: 0,
          paidAmount: 0,
          warrantyUntil: DateTime(2026, 11, 1),
          note: '业主要求色温统一，完工后补拍夜景效果。',
          createdAt: createdAt,
        ),
        WorkOrderRecord(
          id: 'order-4',
          customerId: customer3Id,
          customerName: '顾女士',
          service: '厨房下水返味复查',
          address: '长宁区天山路 1090 弄 6-1102',
          visitAt: DateTime(2026, 5, 16, 10),
          status: '返修中',
          totalAmount: 0,
          depositAmount: 0,
          paidAmount: 0,
          warrantyUntil: DateTime(2026, 5, 20),
          note: '更换弯头后偶发返味，本次重点检查止逆阀和排水坡度。',
          createdAt: createdAt.subtract(const Duration(days: 20)),
        ),
      ],
      quotes: [
        QuoteDraft(
          id: 'quote-1',
          customerId: customer2Id,
          customerName: '李阿姨',
          serviceTitle: '厨卫水管检修',
          status: '待确认',
          depositAmount: 300,
          note: '说明：如现场发现额外隐蔽问题，再按实际配件和工时补差价。保修 90 天。',
          lines: const [
            QuoteLine(title: '上门检测费', quantity: 1, unitPrice: 80),
            QuoteLine(title: '厨卫水路检修', quantity: 1, unitPrice: 260),
            QuoteLine(title: '老化软管更换', quantity: 2, unitPrice: 150),
            QuoteLine(title: '备用配件包', quantity: 1, unitPrice: 120),
          ],
          createdAt: createdAt,
        ),
      ],
    );
  }
}

class CustomerRecord {
  const CustomerRecord({
    required this.id,
    required this.name,
    required this.phone,
    required this.address,
    required this.tag,
    required this.note,
    required this.createdAt,
  });

  final String id;
  final String name;
  final String phone;
  final String address;
  final String tag;
  final String note;
  final DateTime createdAt;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'phone': phone,
    'address': address,
    'tag': tag,
    'note': note,
    'createdAt': createdAt.toIso8601String(),
  };

  factory CustomerRecord.fromJson(Map<String, dynamic> json) {
    return CustomerRecord(
      id: json['id'] as String,
      name: json['name'] as String,
      phone: json['phone'] as String? ?? '',
      address: json['address'] as String? ?? '',
      tag: json['tag'] as String? ?? '',
      note: json['note'] as String? ?? '',
      createdAt: DateTime.parse(json['createdAt'] as String),
    );
  }
}

class WorkOrderRecord {
  const WorkOrderRecord({
    required this.id,
    required this.customerId,
    required this.customerName,
    required this.service,
    required this.address,
    required this.visitAt,
    required this.status,
    required this.totalAmount,
    required this.depositAmount,
    required this.paidAmount,
    required this.warrantyUntil,
    required this.note,
    required this.createdAt,
  });

  final String id;
  final String customerId;
  final String customerName;
  final String service;
  final String address;
  final DateTime visitAt;
  final String status;
  final double totalAmount;
  final double depositAmount;
  final double paidAmount;
  final DateTime warrantyUntil;
  final String note;
  final DateTime createdAt;

  double get dueAmount => _positiveAmount(totalAmount - paidAmount);
  bool get isRepair => status == '返修中';

  Color get statusColor => switch (status) {
    '待报价' => BrandPalette.quiet,
    '待确认' => BrandPalette.blue,
    '待上门' => BrandPalette.blue,
    '进行中' => BrandPalette.green,
    '待尾款' => BrandPalette.brand,
    '返修中' => BrandPalette.red,
    '已完成' => BrandPalette.green,
    _ => BrandPalette.brand,
  };

  IconData get icon => switch (status) {
    '待报价' => CupertinoIcons.doc_text_search,
    '待确认' => CupertinoIcons.doc_plaintext,
    '待上门' => CupertinoIcons.time_solid,
    '进行中' => CupertinoIcons.hammer_fill,
    '待尾款' => CupertinoIcons.money_yen_circle_fill,
    '返修中' => CupertinoIcons.refresh_circled_solid,
    '已完成' => CupertinoIcons.check_mark_circled_solid,
    _ => CupertinoIcons.square_list_fill,
  };

  WorkOrderRecord copyWith({
    String? id,
    String? customerId,
    String? customerName,
    String? service,
    String? address,
    DateTime? visitAt,
    String? status,
    double? totalAmount,
    double? depositAmount,
    double? paidAmount,
    DateTime? warrantyUntil,
    String? note,
    DateTime? createdAt,
  }) {
    return WorkOrderRecord(
      id: id ?? this.id,
      customerId: customerId ?? this.customerId,
      customerName: customerName ?? this.customerName,
      service: service ?? this.service,
      address: address ?? this.address,
      visitAt: visitAt ?? this.visitAt,
      status: status ?? this.status,
      totalAmount: totalAmount ?? this.totalAmount,
      depositAmount: depositAmount ?? this.depositAmount,
      paidAmount: paidAmount ?? this.paidAmount,
      warrantyUntil: warrantyUntil ?? this.warrantyUntil,
      note: note ?? this.note,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'customerId': customerId,
    'customerName': customerName,
    'service': service,
    'address': address,
    'visitAt': visitAt.toIso8601String(),
    'status': status,
    'totalAmount': totalAmount,
    'depositAmount': depositAmount,
    'paidAmount': paidAmount,
    'warrantyUntil': warrantyUntil.toIso8601String(),
    'note': note,
    'createdAt': createdAt.toIso8601String(),
  };

  factory WorkOrderRecord.fromJson(Map<String, dynamic> json) {
    return WorkOrderRecord(
      id: json['id'] as String,
      customerId: json['customerId'] as String,
      customerName: json['customerName'] as String,
      service: json['service'] as String,
      address: json['address'] as String,
      visitAt: DateTime.parse(json['visitAt'] as String),
      status: json['status'] as String,
      totalAmount: (json['totalAmount'] as num?)?.toDouble() ?? 0,
      depositAmount: (json['depositAmount'] as num?)?.toDouble() ?? 0,
      paidAmount: (json['paidAmount'] as num?)?.toDouble() ?? 0,
      warrantyUntil: DateTime.parse(json['warrantyUntil'] as String),
      note: json['note'] as String? ?? '',
      createdAt: DateTime.parse(json['createdAt'] as String),
    );
  }
}

class QuoteDraft {
  const QuoteDraft({
    required this.id,
    required this.customerId,
    required this.customerName,
    required this.serviceTitle,
    required this.status,
    required this.depositAmount,
    required this.note,
    required this.lines,
    required this.createdAt,
  });

  final String id;
  final String customerId;
  final String customerName;
  final String serviceTitle;
  final String status;
  final double depositAmount;
  final String note;
  final List<QuoteLine> lines;
  final DateTime createdAt;

  double get totalAmount =>
      lines.fold(0, (sum, line) => sum + line.quantity * line.unitPrice);

  double get tailAmount => _positiveAmount(totalAmount - depositAmount);

  String get shareText {
    final buffer = StringBuffer()
      ..writeln('$customerName：$serviceTitle')
      ..writeln();
    for (final line in lines) {
      buffer.writeln(
        '${line.title} x ${_numberText(line.quantity)}  ${_formatCurrency(line.unitPrice)}',
      );
    }
    buffer
      ..writeln()
      ..writeln('合计：${_formatCurrency(totalAmount)}')
      ..writeln('定金：${_formatCurrency(depositAmount)}')
      ..writeln('尾款：${_formatCurrency(tailAmount)}');
    if (note.trim().isNotEmpty) {
      buffer
        ..writeln()
        ..writeln(note.trim());
    }
    return buffer.toString().trim();
  }

  QuoteDraft copyWith({
    String? id,
    String? customerId,
    String? customerName,
    String? serviceTitle,
    String? status,
    double? depositAmount,
    String? note,
    List<QuoteLine>? lines,
    DateTime? createdAt,
  }) {
    return QuoteDraft(
      id: id ?? this.id,
      customerId: customerId ?? this.customerId,
      customerName: customerName ?? this.customerName,
      serviceTitle: serviceTitle ?? this.serviceTitle,
      status: status ?? this.status,
      depositAmount: depositAmount ?? this.depositAmount,
      note: note ?? this.note,
      lines: lines ?? this.lines,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'customerId': customerId,
    'customerName': customerName,
    'serviceTitle': serviceTitle,
    'status': status,
    'depositAmount': depositAmount,
    'note': note,
    'lines': lines.map((item) => item.toJson()).toList(),
    'createdAt': createdAt.toIso8601String(),
  };

  factory QuoteDraft.fromJson(Map<String, dynamic> json) {
    return QuoteDraft(
      id: json['id'] as String,
      customerId: json['customerId'] as String,
      customerName: json['customerName'] as String,
      serviceTitle: json['serviceTitle'] as String,
      status: json['status'] as String,
      depositAmount: (json['depositAmount'] as num?)?.toDouble() ?? 0,
      note: json['note'] as String? ?? '',
      lines: (json['lines'] as List<dynamic>? ?? [])
          .map((item) => QuoteLine.fromJson(item as Map<String, dynamic>))
          .toList(),
      createdAt: DateTime.parse(json['createdAt'] as String),
    );
  }
}

class QuoteLine {
  const QuoteLine({
    required this.title,
    required this.quantity,
    required this.unitPrice,
  });

  final String title;
  final double quantity;
  final double unitPrice;

  Map<String, dynamic> toJson() => {
    'title': title,
    'quantity': quantity,
    'unitPrice': unitPrice,
  };

  factory QuoteLine.fromJson(Map<String, dynamic> json) {
    return QuoteLine(
      title: json['title'] as String,
      quantity: (json['quantity'] as num?)?.toDouble() ?? 0,
      unitPrice: (json['unitPrice'] as num?)?.toDouble() ?? 0,
    );
  }
}

class QuoteLineDraft {
  const QuoteLineDraft({
    this.title = '',
    this.quantity = '',
    this.unitPrice = '',
  });

  final String title;
  final String quantity;
  final String unitPrice;

  double get quantityValue => parseAmount(quantity);
  double get unitPriceValue => parseAmount(unitPrice);
  double get total => quantityValue * unitPriceValue;
}

class TimelineItem {
  const TimelineItem({
    required this.title,
    required this.subtitle,
    required this.active,
  });

  final String title;
  final String subtitle;
  final bool active;
}

class BrandPalette {
  static const Color canvas = Color(0xFFF5F0E8);
  static const Color ink = Color(0xFF1F1B17);
  static const Color muted = Color(0xFF70665D);
  static const Color quiet = Color(0xFFAEA39A);
  static const Color line = Color(0xFFE4D8CB);
  static const Color brand = Color(0xFFC86C2D);
  static const Color blue = Color(0xFF4D7C93);
  static const Color green = Color(0xFF5E8666);
  static const Color red = Color(0xFFB35B4C);
}

const List<String> orderStatuses = [
  '待报价',
  '待确认',
  '待上门',
  '进行中',
  '待尾款',
  '已完成',
  '返修中',
];

const List<String> quoteStatuses = ['待确认', '已确认', '已发送'];

List<TimelineItem> orderTimeline(String status) {
  final currentIndex = switch (status) {
    '待报价' => 0,
    '待确认' => 1,
    '待上门' => 2,
    '进行中' => 3,
    '待尾款' => 4,
    '已完成' => 5,
    '返修中' => 4,
    _ => 0,
  };
  const titles = [
    ('客户发来需求', '微信接单后尽快建档'),
    ('报价已发送', '把项目和定金说清楚'),
    ('上门排期', '确认时间、地址和联系人'),
    ('现场服务', '补录完工说明和收款'),
    ('尾款跟进', '离场前确认支付方式'),
    ('订单完成', '保修和售后可继续追踪'),
  ];
  return List.generate(
    titles.length,
    (index) => TimelineItem(
      title: titles[index].$1,
      subtitle: titles[index].$2,
      active: index <= currentIndex,
    ),
  );
}

double parseAmount(String input) {
  final normalized = input.replaceAll(RegExp(r'[^0-9.]'), '');
  return double.tryParse(normalized) ?? 0;
}

String _numberText(double value) {
  if (value == value.roundToDouble()) {
    return value.toInt().toString();
  }
  return value
      .toStringAsFixed(2)
      .replaceAll(RegExp(r'0+$'), '')
      .replaceAll(RegExp(r'\.$'), '');
}

String _formatCurrency(double amount) => '¥${_numberText(amount)}';

double _positiveAmount(double amount) => amount < 0 ? 0 : amount;

String _formatDate(DateTime date) =>
    '${date.year}-${_twoDigits(date.month)}-${_twoDigits(date.day)}';

String _formatTime(DateTime date) =>
    '${_twoDigits(date.hour)}:${_twoDigits(date.minute)}';

String _formatMonthDay(DateTime date) => '${date.month} 月 ${date.day} 日';

String _twoDigits(int value) => value.toString().padLeft(2, '0');

DateTime _dateOnly(DateTime value) =>
    DateTime(value.year, value.month, value.day);

Future<CustomerRecord?> chooseCustomer(
  BuildContext context,
  AppController controller,
) async {
  if (controller.customers.isEmpty) {
    await _showInfoDialog(context, title: '还没有客户', message: '请先创建客户，再录入工单或报价。');
    return null;
  }
  return showCupertinoModalPopup<CustomerRecord>(
    context: context,
    builder: (context) => CupertinoActionSheet(
      title: const Text('选择客户'),
      actions: controller.customers
          .map(
            (customer) => CupertinoActionSheetAction(
              onPressed: () => Navigator.of(context).pop(customer),
              child: Text(customer.name),
            ),
          )
          .toList(),
      cancelButton: CupertinoActionSheetAction(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('取消'),
      ),
    ),
  );
}

Future<String?> chooseStatus(
  BuildContext context, {
  required String initialStatus,
  required String title,
}) {
  return chooseSimpleOption(
    context,
    title: title,
    options: orderStatuses,
    selected: initialStatus,
  );
}

Future<String?> chooseSimpleOption(
  BuildContext context, {
  required String title,
  required List<String> options,
  required String selected,
}) {
  return showCupertinoModalPopup<String>(
    context: context,
    builder: (context) => CupertinoActionSheet(
      title: Text(title),
      actions: options
          .map(
            (option) => CupertinoActionSheetAction(
              onPressed: () => Navigator.of(context).pop(option),
              child: Text(option == selected ? '$option ✓' : option),
            ),
          )
          .toList(),
      cancelButton: CupertinoActionSheetAction(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('取消'),
      ),
    ),
  );
}

Future<DateTime?> showDateTimePickerSheet(
  BuildContext context, {
  required DateTime initial,
  required String title,
  CupertinoDatePickerMode mode = CupertinoDatePickerMode.dateAndTime,
}) async {
  DateTime selected = initial;
  return showCupertinoModalPopup<DateTime>(
    context: context,
    builder: (context) => Container(
      height: 320,
      color: CupertinoColors.systemBackground.resolveFrom(context),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              children: [
                CupertinoButton(
                  padding: EdgeInsets.zero,
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('取消'),
                ),
                Expanded(
                  child: Text(
                    title,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: BrandPalette.ink,
                    ),
                  ),
                ),
                CupertinoButton(
                  padding: EdgeInsets.zero,
                  onPressed: () => Navigator.of(context).pop(selected),
                  child: const Text('完成'),
                ),
              ],
            ),
          ),
          Expanded(
            child: CupertinoDatePicker(
              mode: mode,
              use24hFormat: true,
              initialDateTime: initial,
              onDateTimeChanged: (value) => selected = value,
            ),
          ),
        ],
      ),
    ),
  );
}

Future<void> _showInfoDialog(
  BuildContext context, {
  required String title,
  required String message,
}) {
  return showCupertinoDialog<void>(
    context: context,
    builder: (context) => CupertinoAlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        CupertinoDialogAction(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('知道了'),
        ),
      ],
    ),
  );
}

Future<bool?> _confirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  bool isDestructive = false,
}) {
  return showCupertinoDialog<bool>(
    context: context,
    builder: (context) => CupertinoAlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        CupertinoDialogAction(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('取消'),
        ),
        CupertinoDialogAction(
          isDestructiveAction: isDestructive,
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('继续'),
        ),
      ],
    ),
  );
}
