import 'package:flutter/material.dart';

/// Generates a realistic-looking mock phone screen based on the page description
/// and target text for each tutorial step. Replaces the need for actual screenshots.
class MockPhoneScreen extends StatelessWidget {
  final String pageDescription; // e.g. "国家医保服务平台App首页", "异地就医服务页面"
  final String targetText; // the text the user should tap on
  final String? policyBasis;
  final bool isMedicalApp;

  const MockPhoneScreen({
    super.key,
    required this.pageDescription,
    required this.targetText,
    this.policyBasis,
    this.isMedicalApp = true,
  });

  @override
  Widget build(BuildContext context) {
    if (isMedicalApp) {
      return _buildMedicalAppScreen();
    }
    return _buildGenericScreen();
  }

  Widget _buildMedicalAppScreen() {
    final isHomePage = pageDescription.contains('首页');
    final isFormPage = pageDescription.contains('填写') || pageDescription.contains('上传');
    final isConfirmPage = pageDescription.contains('确认');
    final isListPage = pageDescription.contains('列表') || pageDescription.contains('搜索');
    final isCameraPage = pageDescription.contains('人脸') || pageDescription.contains('识别');
    final isPasswordPage = pageDescription.contains('密码');

    if (isCameraPage) return _buildCameraVerifyScreen();
    if (isPasswordPage) return _buildPasswordScreen();
    if (isFormPage) return _buildFormPage();
    if (isConfirmPage) return _buildConfirmPage();
    if (isListPage) return _buildSearchListPage();
    if (isHomePage) return _buildHomePage();
    return _buildGenericAppPage();
  }

  Widget _buildHomePage() {
    return _PhoneFrame(
      appBarTitle: '国家医保服务平台',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top banner
          Container(
            margin: const EdgeInsets.all(12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFF1A73E8), Color(0xFF1557B0)]),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('医保电子凭证', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(color: Colors.white.withAlpha(40), borderRadius: BorderRadius.circular(6)),
                  child: const Text('立即激活', style: TextStyle(color: Colors.white, fontSize: 12)),
                ),
              ],
            ),
          ),
          // Service grid
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('医保服务', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Color(0xFF1A2332))),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _serviceIcon('异地就医', Icons.flight_takeoff, isTarget: targetText.contains('异地就医')),
                    _serviceIcon('门诊报销', Icons.local_hospital, isTarget: targetText.contains('门诊报销') || targetText.contains('门诊费用')),
                    _serviceIcon('参保登记', Icons.person_add, isTarget: targetText.contains('参保登记')),
                    _serviceIcon('药品查询', Icons.medication, isTarget: targetText.contains('药品目录') || targetText.contains('药品价格')),
                    _serviceIcon('亲情账户', Icons.family_restroom, isTarget: targetText.contains('亲情账户') || targetText.contains('共济')),
                    _serviceIcon('缴费记录', Icons.receipt_long, isTarget: false),
                    _serviceIcon('定点医院', Icons.map, isTarget: false),
                    _serviceIcon('个人中心', Icons.person, isTarget: false),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // Notice banner
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 12),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF8E1),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFFFFE082)),
            ),
            child: const Row(
              children: [
                Icon(Icons.campaign, size: 16, color: Color(0xFFF57C00)),
                SizedBox(width: 8),
                Expanded(
                  child: Text('2026 年度城乡居民医保缴费即将截止',
                      style: TextStyle(fontSize: 11, color: Color(0xFFE65100))),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchListPage() {
    return _PhoneFrame(
      appBarTitle: '药品目录查询',
      body: Column(
        children: [
          // Search bar
          Container(
            margin: const EdgeInsets.all(12),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                const Icon(Icons.search, size: 18, color: Color(0xFF94A3B8)),
                const SizedBox(width: 8),
                Text(
                  targetText.isNotEmpty ? '阿托伐他汀钙片' : '搜索药品名称',
                  style: TextStyle(
                    color: targetText.isNotEmpty ? const Color(0xFF1A2332) : const Color(0xFF94A3B8),
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          // Results
          ...List.generate(4, (i) => Container(
            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: Colors.grey.shade200)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: Text('阿托伐他汀钙片 ${i + 1}0mg×7片', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600))),
                    if (targetText == '详情') ...[
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1A73E8).withAlpha(25),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: const Text('详情 >', style: TextStyle(color: Color(0xFF1A73E8), fontSize: 11)),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Text('集采价: ¥${''}', style: TextStyle(fontSize: 11, color: Color(0xFF64748B))),
                    const Text('3.80', style: TextStyle(fontSize: 13, color: Color(0xFFE53935), fontWeight: FontWeight.w700)),
                    const SizedBox(width: 12),
                    Container(padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1), decoration: BoxDecoration(color: const Color(0xFFE8F5E9), borderRadius: BorderRadius.circular(3)), child: const Text('医保支付', style: TextStyle(fontSize: 9, color: Color(0xFF2E7D32)))),
                  ],
                ),
              ],
            ),
          )),
        ],
      ),
    );
  }

  Widget _buildFormPage() {
    final isFileUpload = pageDescription.contains('上传');
    return _PhoneFrame(
      appBarTitle: pageDescription.contains('备案') ? '异地就医备案' : pageDescription.contains('报销') ? '门诊费用报销' : pageDescription.contains('登记') ? '参保登记' : '信息填写',
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (pageDescription.contains('备案')) ...[
              const Text('备案信息填写', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              _formField('就医地', '北京市'),
              _formField('备案类型', '临时外出就医'),
              _formField('开始日期', '2026-06-20'),
              _formField('结束日期', '2026-12-31'),
            ] else if (pageDescription.contains('登记')) ...[
              const Text('参保信息填写', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              _formField('参保类型', '城乡居民'),
              _formField('姓名', '张三'),
              _formField('身份证号', '110101199001011234'),
              _formField('户籍地址', '北京市朝阳区'),
            ] else ...[
              const Text('费用信息填写', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              _formField('就诊类型', '门诊'),
              _formField('就诊日期', '2026-06-18'),
              const SizedBox(height: 8),
              const Text('费用明细', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              _formField('诊疗费', '¥50.00'),
              _formField('药费', '¥128.50'),
              _formField('检查费', '¥200.00'),
            ],
            if (isFileUpload) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  border: Border.all(color: const Color(0xFFCBD5E1), style: BorderStyle.solid),
                  borderRadius: BorderRadius.circular(10),
                  color: const Color(0xFFF8FAFB),
                ),
                child: const Column(
                  children: [
                    Icon(Icons.cloud_upload_outlined, size: 32, color: Color(0xFF94A3B8)),
                    SizedBox(height: 6),
                    Text('拍照上传 / 从相册选择', style: TextStyle(fontSize: 12, color: Color(0xFF94A3B8))),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 44,
              child: ElevatedButton(
                onPressed: () {},
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF1A73E8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                child: Text(
                  targetText.isNotEmpty ? targetText : '提交',
                  style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildConfirmPage() {
    return _PhoneFrame(
      appBarTitle: '信息确认',
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF0F7FF),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.info_outline, color: Color(0xFF1A73E8), size: 18),
                        SizedBox(width: 8),
                        Expanded(child: Text('请确认以下信息无误', style: TextStyle(fontSize: 13, color: Color(0xFF1A73E8)))),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _confirmRow('就医地', '北京市'),
                  _confirmRow('备案类型', '临时外出就医'),
                  _confirmRow('有效期', '2026-06-20 至 2026-12-31'),
                  _confirmRow('参保人', '张三'),
                  const SizedBox(height: 12),
                  if (policyBasis != null) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF8E1),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFFFE082)),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('📋', style: TextStyle(fontSize: 14)),
                          const SizedBox(width: 8),
                          Expanded(child: Text('政策依据\n$policyBasis', style: const TextStyle(fontSize: 11, color: Color(0xFF795548), height: 1.4))),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          // Bottom bar
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [BoxShadow(color: Colors.black.withAlpha(15), blurRadius: 4, offset: const Offset(0, -2))],
            ),
            child: Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 44,
                    child: OutlinedButton(
                      onPressed: () {},
                      style: OutlinedButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                      child: const Text('返回修改'),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: SizedBox(
                    height: 44,
                    child: ElevatedButton(
                      onPressed: () {},
                      style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF1A73E8), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                      child: Text(targetText.isNotEmpty ? targetText : '确认提交', style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600)),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCameraVerifyScreen() {
    return _PhoneFrame(
      appBarTitle: '人脸识别验证',
      body: Column(
        children: [
          const SizedBox(height: 20),
          const Text('请将人脸对准取景框', style: TextStyle(fontSize: 14, color: Color(0xFF64748B))),
          const SizedBox(height: 16),
          // Camera viewfinder
          Container(
            width: 220, height: 220,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0xFF1A73E8), width: 3),
              color: const Color(0xFF1A2332).withAlpha(15),
            ),
            child: const Center(
              child: Icon(Icons.face, size: 80, color: Color(0xFFCBD5E1)),
            ),
          ),
          const SizedBox(height: 16),
          const Text('请按提示眨眼或点头', style: TextStyle(fontSize: 12, color: Color(0xFF94A3B8))),
          const Spacer(),
          Container(
            margin: const EdgeInsets.all(24),
            width: double.infinity,
            height: 44,
            child: ElevatedButton(
              onPressed: () {},
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF1A73E8), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
              child: const Text('开始验证', style: TextStyle(color: Colors.white, fontSize: 15)),
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildPasswordScreen() {
    return _PhoneFrame(
      appBarTitle: '设置凭证密码',
      body: Column(
        children: [
          const SizedBox(height: 24),
          const Icon(Icons.lock_outline, size: 48, color: Color(0xFF1A73E8)),
          const SizedBox(height: 16),
          const Text('请设置 6 位数字密码', style: TextStyle(fontSize: 14, color: Color(0xFF64748B))),
          const SizedBox(height: 20),
          // Password dots
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(6, (i) => Container(
              margin: const EdgeInsets.symmetric(horizontal: 6),
              width: 16, height: 16,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: i < 3 ? const Color(0xFF1A73E8) : const Color(0xFFCBD5E1), width: 2),
                color: i < 3 ? const Color(0xFF1A73E8) : Colors.transparent,
              ),
            )),
          ),
          const Spacer(),
          Container(
            margin: const EdgeInsets.all(24),
            width: double.infinity,
            height: 44,
            child: ElevatedButton(
              onPressed: () {},
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF1A73E8), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
              child: const Text('确认', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600)),
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildGenericAppPage() {
    return _PhoneFrame(
      appBarTitle: pageDescription,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ...List.generate(3, (i) => ListTile(
              leading: const Icon(Icons.chevron_right, color: Color(0xFF94A3B8)),
              title: Text(targetText.isNotEmpty && i == 1 ? targetText : '选项 ${i + 1}', style: const TextStyle(fontSize: 14)),
              trailing: const Icon(Icons.arrow_forward_ios, size: 14, color: Color(0xFFCBD5E1)),
            )),
          ],
        ),
      ),
    );
  }

  Widget _buildGenericScreen() {
    return _PhoneFrame(
      appBarTitle: pageDescription,
      body: ListView(
        children: List.generate(5, (i) => ListTile(
          leading: const Icon(Icons.settings, color: Color(0xFF64748B)),
          title: Text(targetText.isNotEmpty && i == 2 ? targetText : '设置项 ${i + 1}', style: const TextStyle(fontSize: 14)),
          trailing: const Icon(Icons.chevron_right, color: Color(0xFFCBD5E1)),
        )),
      ),
    );
  }

  Widget _formField(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
          const SizedBox(height: 4),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFB),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Text(value, style: const TextStyle(fontSize: 14, color: Color(0xFF1A2332))),
          ),
        ],
      ),
    );
  }

  Widget _confirmRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Text('$label：', style: const TextStyle(fontSize: 13, color: Color(0xFF64748B))),
          Expanded(child: Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500), textAlign: TextAlign.right)),
        ],
      ),
    );
  }

  Widget _serviceIcon(String label, IconData icon, {bool isTarget = false}) {
    return GestureDetector(
      onTap: () {},
      child: Container(
        width: 68, height: 72,
        decoration: BoxDecoration(
          color: isTarget ? const Color(0xFFE8F4FD) : const Color(0xFFF8FAFB),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: isTarget ? const Color(0xFF1A73E8) : const Color(0xFFE2E8F0), width: isTarget ? 2 : 1),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 22, color: isTarget ? const Color(0xFF1A73E8) : const Color(0xFF64748B)),
            const SizedBox(height: 4),
            Text(label, style: TextStyle(fontSize: 10, color: isTarget ? const Color(0xFF1A73E8) : const Color(0xFF64748B), fontWeight: isTarget ? FontWeight.w600 : FontWeight.w400)),
          ],
        ),
      ),
    );
  }
}

class _PhoneFrame extends StatelessWidget {
  final String appBarTitle;
  final Widget body;

  const _PhoneFrame({required this.appBarTitle, required this.body});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Colors.black.withAlpha(30), blurRadius: 12, offset: const Offset(0, 4))],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Column(
          children: [
            // Status bar
            Container(
              height: 28,
              color: const Color(0xFF1A73E8),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  const Text('09:41', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600)),
                  const Spacer(),
                  const Icon(Icons.signal_cellular_alt, color: Colors.white, size: 14),
                  const SizedBox(width: 4),
                  const Icon(Icons.battery_full, color: Colors.white, size: 14),
                ],
              ),
            ),
            // App bar
            Container(
              height: 44,
              color: const Color(0xFF1A73E8),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  const Icon(Icons.arrow_back_ios, color: Colors.white, size: 16),
                  const SizedBox(width: 8),
                  Expanded(child: Text(appBarTitle, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600))),
                  const Icon(Icons.more_horiz, color: Colors.white, size: 20),
                ],
              ),
            ),
            // Body
            Expanded(child: body),
          ],
        ),
      ),
    );
  }
}
