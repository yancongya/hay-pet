import { serve } from "https://deno.land/std@0.168.0/http/server.ts"
import { createClient } from 'https://esm.sh/@supabase/supabase-js@2'

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
}

serve(async (req) => {
  // Handle CORS preflight requests
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders })
  }

  try {
    // Get the authorization header
    const authHeader = req.headers.get('Authorization')
    if (!authHeader) {
      throw new Error('No authorization header')
    }

    // Create Supabase client
    const supabaseUrl = Deno.env.get('SUPABASE_URL')!
    const supabaseServiceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!
    const supabase = createClient(supabaseUrl, supabaseServiceKey)

    // Verify the user token
    const token = authHeader.replace('Bearer ', '')
    const { data: { user }, error: authError } = await supabase.auth.getUser(token)
    
    if (authError || !user) {
      throw new Error('Invalid token')
    }

    const { method } = req
    const url = new URL(req.url)
    const action = url.searchParams.get('action')

    switch (action) {
      case 'save': {
        const { key, value } = await req.json()
        if (!key || !value) {
          throw new Error('Key and value are required')
        }

        const { error } = await supabase
          .from('user_credentials')
          .upsert({
            user_id: user.id,
            credential_key: key,
            credential_value: value,
            updated_at: new Date().toISOString()
          })

        if (error) throw error

        return new Response(
          JSON.stringify({ success: true }),
          { headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
        )
      }

      case 'get': {
        const key = url.searchParams.get('key')
        if (!key) {
          throw new Error('Key is required')
        }

        const { data, error } = await supabase
          .from('user_credentials')
          .select('credential_value')
          .eq('user_id', user.id)
          .eq('credential_key', key)
          .single()

        if (error && error.code !== 'PGRST116') throw error

        return new Response(
          JSON.stringify({ value: data?.credential_value || null }),
          { headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
        )
      }

      case 'delete': {
        const key = url.searchParams.get('key')
        if (!key) {
          throw new Error('Key is required')
        }

        const { error } = await supabase
          .from('user_credentials')
          .delete()
          .eq('user_id', user.id)
          .eq('credential_key', key)

        if (error) throw error

        return new Response(
          JSON.stringify({ success: true }),
          { headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
        )
      }

      case 'list': {
        const { data, error } = await supabase
          .from('user_credentials')
          .select('credential_key')
          .eq('user_id', user.id)

        if (error) throw error

        return new Response(
          JSON.stringify({ keys: data.map(item => item.credential_key) }),
          { headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
        )
      }

      case 'batch_save': {
        const { credentials } = await req.json()
        if (!credentials || !Array.isArray(credentials)) {
          throw new Error('Credentials array is required')
        }

        const credentialData = credentials.map(({ key, value }) => ({
          user_id: user.id,
          credential_key: key,
          credential_value: value,
          updated_at: new Date().toISOString()
        }))

        const { error } = await supabase
          .from('user_credentials')
          .upsert(credentialData)

        if (error) throw error

        return new Response(
          JSON.stringify({ success: true }),
          { headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
        )
      }

      default:
        throw new Error('Invalid action')
    }
  } catch (error) {
    return new Response(
      JSON.stringify({ error: error.message }),
      { 
        status: 400,
        headers: { ...corsHeaders, 'Content-Type': 'application/json' } 
      }
    )
  }
})