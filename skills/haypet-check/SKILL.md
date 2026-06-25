---
name: haypet-check
description: Hay!Pet 项目自动化检查技能。用于验证代码质量、运行时错误、组件一致性。触发关键词:"检查项目"、"运行检查"、"check project"、"validate"。
---

# Hay!Pet 自动化检查技能

## 用途

一键验证项目健康状态，避免手动检查遗漏。适用于：
- 修改组件后验证一致性
- 删除文件后检查引用
- 提交前全面检查
- 修复 bug 后验证

## 检查脚本

运行以下命令执行完整检查：

```bash
# 在 frontend/ 目录下运行
npm run check
```

如果 `check` 脚本不存在，使用以下命令手动执行：

```bash
# 1. 类型检查
npm run typecheck

# 2. 检查导入的文件是否存在
node scripts/check-imports.js

# 3. 检查组件 props/emit 一致性
node scripts/check-props.js

# 4. 检查 i18n 完整性
node scripts/check-i18n.js
```

## 检查项目

### 1. TypeScript 类型检查
```bash
npm run typecheck
```
- 检查所有类型错误
- 检查未使用的导入/变量

### 2. 文件引用检查
检查所有 `import` 语句引用的文件是否存在：
```bash
node scripts/check-imports.js
```
- 扫描所有 `.vue` 和 `.ts` 文件
- 验证每个 import 路径对应的文件存在
- 输出缺失的文件列表

### 3. 组件 Props 检查
检查组件的 `defineProps` 和实际使用是否匹配：
```bash
node scripts/check-props.js
```
- 扫描所有 `.vue` 文件
- 提取 `defineProps` 定义
- 检查父组件传递的 props 是否在定义中
- 输出不匹配的警告

### 4. i18n 完整性检查
检查所有用户可见文本是否已国际化：
```bash
node scripts/check-i18n.js
```
- 扫描所有 `.vue` 文件
- 检查硬编码的中文/英文文本
- 输出未使用 `t()` 的文本

## 检查脚本实现

### scripts/check-imports.js

```javascript
const fs = require('fs');
const path = require('path');
const glob = require('glob');

const SRC_DIR = path.resolve(__dirname, '../src');

// 获取所有 Vue 和 TS 文件
const files = glob.sync(`${SRC_DIR}/**/*.{vue,ts}`);

let errors = [];

files.forEach(file => {
  const content = fs.readFileSync(file, 'utf8');
  const importRegex = /import\s+.*?\s+from\s+['"]([^'"]+)['"]/g;
  let match;
  
  while ((match = importRegex.exec(content)) !== null) {
    const importPath = match[1];
    
    // 跳过 node_modules 和别名导入
    if (!importPath.startsWith('.') && !importPath.startsWith('@/')) continue;
    
    // 解析实际路径
    let resolvedPath = importPath;
    if (importPath.startsWith('@/')) {
      resolvedPath = path.resolve(SRC_DIR, importPath.slice(2));
    } else {
      resolvedPath = path.resolve(path.dirname(file), importPath);
    }
    
    // 添加可能的扩展名
    const extensions = ['', '.ts', '.vue', '.js'];
    const exists = extensions.some(ext => fs.existsSync(resolvedPath + ext));
    
    if (!exists) {
      errors.push({
        file: path.relative(SRC_DIR, file),
        import: importPath,
        resolved: path.relative(SRC_DIR, resolvedPath),
      });
    }
  }
});

if (errors.length > 0) {
  console.error('❌ 发现缺失的导入文件:');
  errors.forEach(e => {
    console.error(`  ${e.file}: import '${e.import}' -> ${e.resolved}`);
  });
  process.exit(1);
} else {
  console.log('✅ 所有导入文件存在');
}
```

### scripts/check-props.js

```javascript
const fs = require('fs');
const path = require('path');
const glob = require('glob');

const SRC_DIR = path.resolve(__dirname, '../src');

// 获取所有 Vue 文件
const files = glob.sync(`${SRC_DIR}/**/*.vue`);

let warnings = [];

files.forEach(file => {
  const content = fs.readFileSync(file, 'utf8');
  const relativePath = path.relative(SRC_DIR, file);
  
  // 提取 defineProps
  const propsMatch = content.match(/defineProps<\{([^}]+)\}>/s);
  if (!propsMatch) return;
  
  const propsContent = propsMatch[1];
  const propNames = [...propsContent.matchAll(/(\w+)\s*[?]?:/g)].map(m => m[1]);
  
  // 检查模板中使用的 props
  const templateMatch = content.match(/<template>([\s\S]*)<\/template>/);
  if (!templateMatch) return;
  
  const template = templateMatch[1];
  
  // 检查 :prop="value" 绑定
  const bindings = [...template.matchAll(/:(\w+)=/g)].map(m => m[1]);
  
  // 检查未定义的 prop 使用
  bindings.forEach(binding => {
    if (binding.startsWith('on') || binding.startsWith('v-')) return;
    if (!propNames.includes(binding) && !['class', 'style', 'key', 'ref'].includes(binding)) {
      warnings.push({
        file: relativePath,
        prop: binding,
        defined: propNames,
      });
    }
  });
});

if (warnings.length > 0) {
  console.warn('⚠️ 发现可能的 prop 不匹配:');
  warnings.forEach(w => {
    console.warn(`  ${w.file}: 使用了 '${w.prop}'，但 defineProps 中未定义`);
    console.warn(`    已定义: ${w.defined.join(', ')}`);
  });
} else {
  console.log('✅ 所有组件 props 一致');
}
```

### scripts/check-i18n.js

```javascript
const fs = require('fs');
const path = require('path');
const glob = require('glob');

const SRC_DIR = path.resolve(__dirname, '../src');

// 获取所有 Vue 文件
const files = glob.sync(`${SRC_DIR}/**/*.vue`);

let issues = [];

files.forEach(file => {
  const content = fs.readFileSync(file, 'utf8');
  const relativePath = path.relative(SRC_DIR, file);
  
  // 提取模板内容
  const templateMatch = content.match(/<template>([\s\S]*)<\/template>/);
  if (!templateMatch) return;
  
  const template = templateMatch[1];
  
  // 检查硬编码的中文
  const chineseRegex = /[\u4e00-\u9fa5]+/g;
  const chineseMatches = template.match(chineseRegex);
  
  if (chineseMatches) {
    // 排除注释和 t() 调用中的中文
    const lines = template.split('\n');
    lines.forEach((line, index) => {
      // 跳过注释
      if (line.includes('<!--')) return;
      // 跳过 t() 调用
      if (line.includes("t('") || line.includes('t("')) return;
      
      const chinese = line.match(chineseRegex);
      if (chinese) {
        issues.push({
          file: relativePath,
          line: index + 1,
          text: chinese.join(' '),
        });
      }
    });
  }
});

if (issues.length > 0) {
  console.warn('⚠️ 发现可能未国际化的文本:');
  issues.forEach(i => {
    console.warn(`  ${i.file}:${i.line}: "${i.text}"`);
  });
} else {
  console.log('✅ 所有文本已国际化');
}
```

## 使用场景

### 1. 修改组件后
```bash
npm run check
```

### 2. 删除文件后
```bash
npm run check:imports
```

### 3. 提交前
```bash
npm run check && git commit
```

### 4. 修复 bug 后
```bash
npm run check
```

## 集成到 package.json

在 `frontend/package.json` 中添加：

```json
{
  "scripts": {
    "check": "npm run typecheck && node scripts/check-imports.js && node scripts/check-props.js && node scripts/check-i18n.js",
    "check:imports": "node scripts/check-imports.js",
    "check:props": "node scripts/check-props.js",
    "check:i18n": "node scripts/check-i18n.js"
  }
}
```

## 注意事项

1. **check-props.js** 可能有误报（如动态 prop 名），需要人工确认
2. **check-i18n.js** 可能有误报（如注释中的中文），需要人工确认
3. 建议在 CI/CD 中集成 `npm run check` 作为质量门禁
4. 脚本依赖 `glob` 包，如果未安装需先 `npm install glob`
