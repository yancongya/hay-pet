import { defineConfig } from 'vite'
import vue from '@vitejs/plugin-vue'
import { resolve } from 'path'

// https://vitejs.dev/config/
export default defineConfig({
  plugins: [vue()],
  resolve: {
    alias: {
      '@': resolve(__dirname, 'src')
    }
  },
  css: {
    preprocessorOptions: {
      scss: {
        api: 'modern-compiler' // 使用现代 Sass API
      }
    }
  },
  server: {
    port: 5195,
    proxy: {
      '/supabase-proxy': {
        target: 'https://SUPABASE_PROJECT_REF_PLACEHOLDER.supabase.co',
        changeOrigin: true,
        secure: false,
        rewrite: (path) => path.replace(/^\/supabase-proxy/, ''),
        configure: (proxy, _options) => {
          proxy.on('error', (err, _req, _res) => {
            console.error('proxy error', err);
          });
          proxy.on('proxyReq', (proxyReq, req, _res) => {
            // 确保请求头中包含正确的Content-Type和字符编码
            if (req.method === 'POST' || req.method === 'PATCH') {
              proxyReq.setHeader('Content-Type', 'application/json; charset=utf-8');
              proxyReq.setHeader('Accept-Charset', 'utf-8');
            }
          });
          proxy.on('proxyRes', (proxyRes, req, _res) => {
            // 确保响应头包含正确的字符编码
            if (proxyRes.headers['content-type'] && proxyRes.headers['content-type'].includes('application/json')) {
              proxyRes.headers['content-type'] = 'application/json; charset=utf-8';
            }
          });
        }
      },
      '/volcengine-proxy': {
        target: 'https://ark.cn-beijing.volces.com',
        changeOrigin: true,
        secure: true,
        rewrite: (path) => path.replace(/^\/volcengine-proxy/, ''),
        configure: (proxy, _options) => {
          proxy.on('error', (err, _req, _res) => {
            console.error('volcengine proxy error', err);
          });
          proxy.on('proxyReq', (proxyReq, req, _res) => {
            console.log('Volcengine proxy request:', req.method, req.url);
          });
        }
      },
      '/tongyi-proxy': {
        target: 'https://dashscope.aliyuncs.com',
        changeOrigin: true,
        secure: true,
        rewrite: (path) => path.replace(/^\/tongyi-proxy/, ''),
        configure: (proxy, _options) => {
          proxy.on('error', (err, _req, _res) => {
            console.error('tongyi proxy error', err);
          });
          proxy.on('proxyReq', (proxyReq, req, _res) => {
            console.log('Tongyi proxy request:', req.method, req.url);
          });
        }
      }
    }
  },
  test: {
    environment: 'jsdom'
  }
})
