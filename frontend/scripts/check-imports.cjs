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
    
    // Vite 的 ?raw 是加载指令，不属于磁盘文件名。仍检查原始文件存在。
    const filesystemPath = importPath.replace(/\?raw$/, '');
    const resolvedPath = filesystemPath.startsWith('@/')
      ? path.resolve(SRC_DIR, filesystemPath.slice(2))
      : path.resolve(path.dirname(file), filesystemPath);
    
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
