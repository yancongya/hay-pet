import { serve } from "https://deno.land/std@0.168.0/http/server.ts"
import { createClient } from 'https://esm.sh/@supabase/supabase-js@2'

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
}

interface CredentialRequest {
  action: 'save' | 'get' | 'delete' | 'list'
  provider?: string
  data?: string
}

// AES-256加密密钥（在生产环境中应该从环境变量获取）
const ENCRYPTION_KEY = Deno.env.get('CREDENTIAL_ENCRYPTION_KEY') || 'your-32-char-secret-key-here!!'

// 简单的AES加密实现（生产环境建议使用更强的加密）
async function encrypt(text: string): Promise<string> {
  const encoder = new TextEncoder()
  const data = encoder.encode(text)
  
  // 使用Web Crypto API进行AES-GCM加密
  const key = await crypto.subtle.importKey(
    'raw',
    encoder.encode(ENCRYPTION_KEY.slice(0, 32)),
    { name: 'AES-GCM' },
    false,
    ['encrypt']
  )
  
  const iv = crypto.getRandomValues(new Uint8Array(12))
  const encrypted = await crypto.subtle.encrypt(
    { name: 'AES-GCM', iv },
    key,
    data
  )
  
  // 将IV和加密数据组合并转换为base64
  const combined = new Uint8Array(iv.length + encrypted.byteLength)
  combined.set(iv)
  combined.set(new Uint8Array(encrypted), iv.length)
  
  return btoa(String.fromCharCode(...combined))
}

async function decrypt(encryptedText: string): Promise<string> {
  try {
    const encoder = new TextEncoder()
    const decoder = new TextDecoder()
    
    // 从base64解码
    const combined = new Uint8Array(
      atob(encryptedText).split('').map(char => char.charCodeAt(0))
    )
    
    const iv = combined.slice(0, 12)
    const encrypted = combined.slice(12)
    
    const key = await crypto.subtle.importKey(
      'raw',
      encoder.encode(ENCRYPTION_KEY.slice(0, 32)),
      { name: 'AES-GCM' },
      false,
      ['decrypt']
    )
    
    const decrypted = await crypto.subtle.decrypt(
      { name: 'AES-GCM', iv },
      key,
      encrypted
    )
    
    return decoder.decode(decrypted)
  } catch (error) {
    console.error('解密失败:', error)
    throw new Error('解密失败')
  }
}

serve(async (req) => {
  // 处理CORS预检请求
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders })
  }

  try {
    // 验证授权
    const authHeader = req.headers.get('Authorization')
    if (!authHeader) {
      throw new Error('缺少授权头')
    }

    // 创建Supabase客户端
    const supabaseClient = createClient(
      Deno.env.get('SUPABASE_URL') ?? '',
      Deno.env.get('SUPABASE_ANON_KEY') ?? '',
      {
        global: {
          headers: { Authorization: authHeader },
        },
      }
    )

    // 获取当前用户
    const { data: { user }, error: userError } = await supabaseClient.auth.getUser()
    if (userError || !user) {
      throw new Error('用户未认证')
    }

    const { action, provider, data }: CredentialRequest = await req.json()

    switch (action) {
      case 'save': {
        if (!provider || !data) {
          throw new Error('缺少必要参数')
        }

        const encryptedData = await encrypt(data)
        
        const { error } = await supabaseClient
          .from('user_credentials')
          .upsert({
            user_id: user.id,
            provider,
            encrypted_data: encryptedData,
            updated_at: new Date().toISOString()
          })

        if (error) throw error

        return new Response(
          JSON.stringify({ success: true, message: '凭证保存成功' }),
          { headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
        )
      }

      case 'get': {
        if (!provider) {
          throw new Error('缺少provider参数')
        }

        const { data: credential, error } = await supabaseClient
          .from('user_credentials')
          .select('encrypted_data')
          .eq('user_id', user.id)
          .eq('provider', provider)
          .single()

        if (error) {
          if (error.code === 'PGRST116') {
            // 记录不存在
            return new Response(
              JSON.stringify({ success: true, data: null }),
              { headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
            )
          }
          throw error
        }

        const decryptedData = await decrypt(credential.encrypted_data)

        return new Response(
          JSON.stringify({ success: true, data: decryptedData }),
          { headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
        )
      }

      case 'delete': {
        if (!provider) {
          throw new Error('缺少provider参数')
        }

        const { error } = await supabaseClient
          .from('user_credentials')
          .delete()
          .eq('user_id', user.id)
          .eq('provider', provider)

        if (error) throw error

        return new Response(
          JSON.stringify({ success: true, message: '凭证删除成功' }),
          { headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
        )
      }

      case 'list': {
        const { data: credentials, error } = await supabaseClient
          .from('user_credentials')
          .select('provider, created_at, updated_at')
          .eq('user_id', user.id)

        if (error) throw error

        return new Response(
          JSON.stringify({ success: true, data: credentials }),
          { headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
        )
      }

      default:
        throw new Error('不支持的操作')
    }
  } catch (error) {
    console.error('Edge Function错误:', error)
    return new Response(
      JSON.stringify({ 
        success: false, 
        error: error.message || '服务器内部错误' 
      }),
      { 
        status: 400,
        headers: { ...corsHeaders, 'Content-Type': 'application/json' } 
      }
    )
  }
})