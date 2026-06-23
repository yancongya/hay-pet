# Hay!Pet 2.0 项目状态

## 当前阶段

**Phase 0: 项目初始化** - 已完成

## 已完成

- [x] 创建 .gitignore
- [x] 创建 AGENTS.md (AI 助手指引)
- [x] 创建 REFACTOR_PLAN.md (重构计划)
- [x] 创建 PROJECT.md (项目定义)
- [x] 创建 config.json (GSD 配置)
- [x] 创建研究文档 (STACK/FEATURES/ARCHITECTURE/PITFALLS)
- [x] 创建需求文档 (REQUIREMENTS.md)
- [x] 创建路线图 (ROADMAP.md)
- [x] 旧代码移至 reference/hay-pet-v1/
- [x] UI 素材移至 reference/ui-design/

## 进行中

- [ ] Phase 1: 后端骨架

## 待办

- [ ] Phase 2: 核心 API
- [ ] Phase 3: 前端骨架
- [ ] Phase 4: 核心页面
- [ ] Phase 5: 扩展 API
- [ ] Phase 6: 扩展页面
- [ ] Phase 7: 同步系统
- [ ] Phase 8: 备份系统
- [ ] Phase 9: AI 集成
- [ ] Phase 10: Skills & Plugins
- [ ] Phase 11: 测试与部署

## 决策记录

### 2026-06-23

1. **技术栈选型**: FastAPI + SQLite + Vue 3 + Ant Design Vue
   - 理由: 参照 BeeCount-Cloud 成熟架构，单容器部署，零外部依赖

2. **UI 框架**: 从 Element Plus 切换到 Ant Design Vue
   - 理由: 企业级组件库，完善的 TypeScript 支持，Design Token 系统

3. **数据库**: 从 Supabase 切换到自建 SQLite
   - 理由: 数据自主掌控，无第三方依赖，支持离线使用

4. **认证系统**: 从 Supabase Auth 切换到自建 JWT
   - 理由: 完全自主控制，支持设备管理，可扩展 2FA

## 参考资源

| 路径 | 用途 |
|---|---|
| reference/BeeCount-Cloud/ | 后端架构参考 |
| reference/hay-pet-v1/ | 旧版代码参考 |
| reference/honeycomb/ | Skills/Plugins 参考 |
| reference/ui-design/ | UI 设计素材 |
