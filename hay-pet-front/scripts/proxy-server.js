/**
 * 简单的CORS代理服务器
 * 用于解决123云盘API的跨域问题
 */

import express from 'express'
import { createProxyMiddleware } from 'http-proxy-middleware'
import cors from 'cors'

const app = express()
const PORT = 3001

// 启用CORS
app.use(cors({
  origin: [
    'http://localhost:5173',
    'http://127.0.0.1:5173',
    'http://localhost:5195',
    'http://127.0.0.1:5195',
    'http://localhost:5196',
    'http://127.0.0.1:5196',
    'http://localhost:5197',
    'http://127.0.0.1:5197'
  ],
  credentials: true
}))

// 代理123云盘API
app.use('/api/123pan', createProxyMiddleware({
  target: 'https://open-api.123pan.com',
  changeOrigin: true,
  pathRewrite: {
    '^/api/123pan': ''
  },
  logLevel: 'debug',
  onProxyReq: (proxyReq, req, res) => {
    console.log('=== 代理请求 ===')
    console.log('原始请求:', req.method, req.url)
    console.log('目标URL:', proxyReq.path)
    console.log('请求头:', req.headers)
    console.log('================')
  },
  onProxyRes: (proxyRes, req, res) => {
    console.log('=== 代理响应 ===')
    console.log('状态码:', proxyRes.statusCode)
    console.log('原始请求:', req.url)
    console.log('响应头:', proxyRes.headers)
    console.log('================')
  },
  onError: (err, req, res) => {
    console.error('=== 代理错误 ===')
    console.error('错误信息:', err.message)
    console.error('请求URL:', req.url)
    console.error('================')
    res.status(500).json({ error: '代理服务器错误', message: err.message })
  }
}))

// 健康检查端点
app.get('/health', (req, res) => {
  res.json({ status: 'ok', message: '代理服务器运行正常' })
})

app.listen(PORT, () => {
  console.log(`CORS代理服务器运行在 http://localhost:${PORT}`)
  console.log(`123云盘API代理地址: http://localhost:${PORT}/api/123pan`)
  console.log('代理服务器启动成功，等待请求...')
})

// 添加进程退出处理
process.on('SIGINT', () => {
  console.log('收到SIGINT信号，正在关闭服务器...')
  process.exit(0)
})

process.on('SIGTERM', () => {
  console.log('收到SIGTERM信号，正在关闭服务器...')
  process.exit(0)
})

// 添加未捕获异常处理
process.on('uncaughtException', (error) => {
  console.error('未捕获的异常:', error)
  process.exit(1)
})

process.on('unhandledRejection', (reason, promise) => {
  console.error('未处理的Promise拒绝:', reason)
  process.exit(1)
})
