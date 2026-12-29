---
name: source-boundary-audit
description: 审查本仓库新增/移动的公开文件或测试、缺失上游模块、第三方资源来源、敏感材料和源码导出边界时使用；普通已允许文件的小改动无需扩展为全库调查。
---

# 公开源码边界与来源审计

遵守[共享规则](../../PROJECT_GUIDE.md)。按需读取[源码范围](../../../docs/SOURCE_BUILD.md)、[分发条件](../../../docs/THIRD_PARTY.md)和[发布说明](../../../docs/RELEASING.md)；历史 PR 只用于追溯，不替代当前树。

## 开源与验证

项目源码、测试、工具、文档直接随 Git 分发。检查新增文件来源和第三方许可，排除凭据、个人书籍、设备日志与本机配置。

从仓库根目录运行 `python tools/check_public_source.py --revision <完整提交 SHA>`。区分已提交树与未提交改动，报告失败文件与类型，避免打印敏感值。
