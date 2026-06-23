# Hay!Pet 2.0 项目状态

## 当前阶段

**Phase 1: Skills & Plugins** - 待执行

## 路线图

| 阶段 | 内容 | 状态 |
|---|---|---|
| Phase 1 | Skills & Plugins | 🔄 待执行 |
| Phase 2 | 前端骨架 | ⏳ 待执行 |
| Phase 3 | 前端核心页面 | ⏳ 待执行 |
| Phase 4 | 前端扩展页面 | ⏳ 待执行 |
| Phase 5 | 后端骨架 | ⏳ 待执行 |
| Phase 6 | 后端核心 API | ⏳ 待执行 |
| Phase 7 | 后端扩展 API | ⏳ 待执行 |
| Phase 8 | 前后端联调 | ⏳ 待执行 |
| Phase 9 | 同步系统 | ⏳ 待执行 |
| Phase 10 | 备份系统 | ⏳ 待执行 |
| Phase 11 | AI 集成 | ⏳ 待执行 |
| Phase 12 | 测试与部署 | ⏳ 待执行 |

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

## 执行顺序说明

**前端优先策略:**
1. 先实现前端框架和页面 (Phase 1-4)
2. 用户确认 UI/UX 满意后
3. 再实现后端 API (Phase 5-7)
4. 最后前后端联调 (Phase 8)

**Skills 优先策略:**
- Phase 1 创建 Skills & Plugins
- 指导后续所有阶段的开发规范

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

5. **执行顺序**: 前端优先 + Skills 优先
   - 理由: 先确认 UI/UX，再实现后端；Skills 指导开发规范

## 参考资源

| 路径 | 用途 |
|---|---|
| reference/BeeCount-Cloud/ | 后端架构参考 |
| reference/hay-pet-v1/ | 旧版代码参考 |
| reference/honeycomb/ | Skills/Plugins 参考 |
| reference/ui-design/ | UI 设计素材 |
