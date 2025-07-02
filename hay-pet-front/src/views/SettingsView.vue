<template>
  <div class="settings-view">
    <!-- 页面标题栏 -->
    <PageHeaderBar
      title="应用设置"
      subtitle="个性化您的 Hay!Pet 体验"
      add-button-text="保存设置"
      @add-click="saveAllSettings"
    />

    <!-- 设置内容 -->
    <div class="settings-list">
        <!-- 通用设置卡片 -->
        <el-card class="settings-card" shadow="hover">
          <template #header>
            <div class="card-header">
              <el-icon class="header-icon"><Setting /></el-icon>
              <div class="card-text-content">
                <span class="card-title">通用设置</span>
                <span class="card-subtitle">配置应用的基本偏好</span>
              </div>
            </div>
          </template>

          <div class="card-content">
            <!-- 加载状态 -->
            <div v-if="settingsLoading" class="settings-skeleton">
              <el-skeleton animated>
                <template #template>
                  <div v-for="i in 4" :key="i" class="setting-item">
                    <div class="setting-left">
                      <el-skeleton-item variant="circle" style="width: 20px; height: 20px;" />
                      <div style="margin-left: 12px; flex: 1;">
                        <el-skeleton-item variant="text" style="width: 80px; height: 16px;" />
                      </div>
                    </div>
                    <div class="setting-right">
                      <el-skeleton-item variant="text" style="width: 160px; height: 32px;" />
                    </div>
                  </div>
                </template>
              </el-skeleton>
            </div>
            <!-- 实际内容 -->
            <template v-else>
              <!-- 体重单位设置 -->
              <div class="setting-item">
              <div class="setting-left">
                <el-icon class="setting-icon"><Platform /></el-icon>
                <div class="setting-title">体重单位</div>
              </div>
              <div class="setting-right">
                <el-radio-group v-model="settings.weightUnit" size="small">
                  <el-radio-button
                    v-for="unit in weightUnits"
                    :key="unit.value"
                    :value="unit.value"
                  >
                    {{ unit.label }}
                  </el-radio-button>
                </el-radio-group>
              </div>
            </div>

            <!-- 日期格式设置 -->
            <div class="setting-item">
              <div class="setting-left">
                <el-icon class="setting-icon"><Calendar /></el-icon>
                <div class="setting-title">日期格式</div>
              </div>
              <div class="setting-right">
                <el-select
                  v-model="settings.dateFormat"
                  placeholder="选择日期格式"
                  size="small"
                  style="width: 160px"
                  @change="handleDateFormatChange"
                >
                  <el-option
                    v-for="format in dateFormats"
                    :key="format.value"
                    :label="format.label"
                    :value="format.value"
                  />
                </el-select>
              </div>
            </div>

            <!-- 主题设置 -->
            <div class="setting-item">
              <div class="setting-left">
                <el-icon class="setting-icon"><Sunny /></el-icon>
                <div class="setting-title">主题模式</div>
              </div>
              <div class="setting-right">
                <el-select
                  v-model="settings.theme"
                  placeholder="选择主题"
                  size="small"
                  style="width: 160px"
                  @change="handleThemeChange"
                >
                  <el-option
                    v-for="theme in themeOptions"
                    :key="theme.value"
                    :label="theme.label"
                    :value="theme.value"
                  />
                </el-select>
              </div>
            </div>

            <!-- 通知设置 -->
            <div class="setting-item">
              <div class="setting-left">
                <el-icon class="setting-icon"><Bell /></el-icon>
                <div class="setting-title">应用通知</div>
              </div>
              <div class="setting-right">
                <el-switch
                  v-model="settings.notificationsEnabled"
                  @change="handleNotificationChange"
                />
              </div>
            </div>
            </template>
          </div>
        </el-card>

        <!-- 账户设置卡片 -->
        <el-card class="settings-card" shadow="hover">
          <template #header>
            <div class="card-header">
              <el-icon class="header-icon"><User /></el-icon>
              <div class="card-text-content">
                <span class="card-title">账户设置</span>
                <span class="card-subtitle">管理您的账户信息</span>
              </div>
            </div>
          </template>

          <div class="card-content">
            <!-- 加载状态 -->
            <div v-if="settingsLoading" class="account-skeleton">
              <el-skeleton animated>
                <template #template>
                  <div v-for="i in 2" :key="i" class="setting-item">
                    <div class="setting-left">
                      <el-skeleton-item variant="circle" style="width: 20px; height: 20px;" />
                      <div style="margin-left: 12px; flex: 1;">
                        <el-skeleton-item variant="text" style="width: 80px; height: 16px; margin-bottom: 4px;" />
                        <el-skeleton-item variant="text" style="width: 120px; height: 12px;" />
                      </div>
                    </div>
                    <div class="setting-right">
                      <el-skeleton-item variant="text" style="width: 80px; height: 28px;" />
                    </div>
                  </div>
                </template>
              </el-skeleton>
            </div>
            <!-- 实际内容 -->
            <template v-else>
              <!-- 邮箱信息 -->
              <div class="setting-item">
              <div class="setting-left">
                <el-icon class="setting-icon"><Message /></el-icon>
                <div class="setting-title">邮箱地址</div>
                <div class="setting-email">{{ userEmail }}</div>
              </div>
              <div class="setting-right">
                <el-tag type="success" size="small">
                  <el-icon><CircleCheck /></el-icon>
                  已验证
                </el-tag>
              </div>
            </div>

            <!-- 密码管理 -->
            <div class="setting-item">
              <div class="setting-left">
                <el-icon class="setting-icon"><Lock /></el-icon>
                <div class="setting-title">密码管理</div>
              </div>
              <div class="setting-right">
                <el-button
                  type="primary"
                  size="small"
                  @click="showChangePasswordDialog = true"
                >
                  <el-icon><Edit /></el-icon>
                  修改密码
                </el-button>
              </div>
            </div>
            </template>
          </div>
        </el-card>

        <!-- 首页设置卡片 -->
        <el-card class="settings-card" shadow="hover">
          <template #header>
            <div class="card-header">
              <el-icon class="header-icon"><Grid /></el-icon>
              <div class="card-text-content">
                <span class="card-title">首页设置</span>
                <span class="card-subtitle">拖拽调整板块顺序，点击开关控制显示/隐藏</span>
              </div>
            </div>
          </template>

          <div class="card-content">
            <!-- 加载状态 -->
            <div v-if="settingsLoading" class="dashboard-settings-skeleton">
              <el-skeleton animated>
                <template #template>
                  <div v-for="i in 4" :key="i" class="dashboard-item-skeleton">
                    <div class="skeleton-left">
                      <el-skeleton-item variant="circle" style="width: 20px; height: 20px;" />
                      <el-skeleton-item variant="circle" style="width: 24px; height: 24px; margin-left: 12px;" />
                      <el-skeleton-item variant="text" style="width: 120px; height: 16px; margin-left: 8px;" />
                    </div>
                    <div class="skeleton-right">
                      <el-skeleton-item variant="text" style="width: 60px; height: 20px; margin-right: 8px;" />
                      <el-skeleton-item variant="text" style="width: 40px; height: 24px;" />
                    </div>
                  </div>
                  <div class="skeleton-actions">
                    <el-skeleton-item variant="text" style="width: 100px; height: 32px; margin-right: 16px;" />
                    <el-skeleton-item variant="text" style="width: 80px; height: 32px;" />
                  </div>
                </template>
              </el-skeleton>
            </div>
            <!-- 实际内容 -->
            <DashboardBlockManager v-else />
          </div>
        </el-card>

        <!-- AI分析设置卡片 -->
        <el-card class="settings-card" shadow="hover">
          <template #header>
            <div class="card-header">
              <el-icon class="header-icon"><DataAnalysis /></el-icon>
              <div class="card-text-content">
                <span class="card-title">AI分析设置</span>
                <span class="card-subtitle">配置智能分析功能</span>
              </div>
            </div>
          </template>

          <div class="card-content">
            <!-- AI模式选择 -->
            <div class="setting-item">
              <div class="setting-left">
                <el-icon class="setting-icon"><Cpu /></el-icon>
                <div class="setting-title">AI模式</div>
                <div class="setting-description">选择AI分析的运行模式</div>
              </div>
              <div class="setting-right">
                <el-radio-group v-model="settings.aiConfig.mode" size="small">
                  <el-radio-button value="webllm">
                    <el-icon><Lock /></el-icon>
                    本地模式
                  </el-radio-button>
                  <el-radio-button value="cloud">
                    <el-icon><Link /></el-icon>
                    云端模式
                  </el-radio-button>
                </el-radio-group>
              </div>
            </div>



            <!-- WebLLM本地模式配置 -->
            <div v-if="settings.aiConfig.mode === 'webllm'" class="setting-group">
              <div class="group-title">本地模式配置</div>

              <!-- 加载状态 -->
              <div v-if="aiConfigLoading" class="webllm-skeleton">
                <el-skeleton animated>
                  <template #template>
                    <div v-for="i in 3" :key="i" class="setting-item">
                      <div class="setting-left">
                        <el-skeleton-item variant="circle" style="width: 20px; height: 20px;" />
                        <div style="margin-left: 12px; flex: 1;">
                          <el-skeleton-item variant="text" style="width: 100px; height: 16px; margin-bottom: 4px;" />
                          <el-skeleton-item variant="text" style="width: 140px; height: 12px;" />
                        </div>
                      </div>
                      <div class="setting-right">
                        <el-skeleton-item variant="text" style="width: 160px; height: 32px;" />
                      </div>
                    </div>
                  </template>
                </el-skeleton>
              </div>

              <!-- 实际内容 -->
              <template v-else>
                <!-- 模型选择 -->
                <div class="setting-item">
                <div class="setting-left">
                  <el-icon class="setting-icon"><Box /></el-icon>
                  <div class="setting-title">AI模型</div>
                  <div class="setting-description">选择本地AI模型</div>
                </div>
                <div class="setting-right">
                  <el-select v-model="settings.aiConfig.webllm.model" size="small" style="width: 160px">
                    <el-option value="phi-3-mini" label="Phi-3 Mini (2.4GB)">
                      <span>Phi-3 Mini</span>
                      <span style="float: right; color: #8492a6; font-size: 12px">2.4GB</span>
                    </el-option>
                    <el-option value="llama-3.1-8b" label="Llama-3.1 8B (4.8GB)">
                      <span>Llama-3.1 8B</span>
                      <span style="float: right; color: #8492a6; font-size: 12px">4.8GB</span>
                    </el-option>
                    <el-option value="qwen2-7b" label="Qwen2 7B (4.2GB)">
                      <span>Qwen2 7B</span>
                      <span style="float: right; color: #8492a6; font-size: 12px">4.2GB</span>
                    </el-option>
                  </el-select>
                </div>
              </div>

              <!-- 模型状态和下载 -->
              <div class="setting-item">
                <div class="setting-left">
                  <el-icon class="setting-icon"><Download /></el-icon>
                  <div class="setting-title">模型状态</div>
                  <div class="setting-description">当前模型的下载和加载状态</div>
                </div>
                <div class="setting-right">
                  <div class="model-status-controls">
                    <el-tag
                      :type="getModelStatusType()"
                      size="small"
                      class="status-tag"
                    >
                      {{ getModelStatusText() }}
                    </el-tag>

                    <!-- 下载/加载按钮 -->
                    <el-button
                      v-if="!isModelReady()"
                      type="primary"
                      size="small"
                      :loading="modelDownloading"
                      @click="downloadModel"
                      class="download-btn"
                    >
                      <el-icon v-if="!modelDownloading"><Download /></el-icon>
                      {{ modelDownloading ? '下载中...' : '下载模型' }}
                    </el-button>

                    <el-button
                      v-else
                      type="success"
                      size="small"
                      disabled
                    >
                      <el-icon><CircleCheck /></el-icon>
                      已就绪
                    </el-button>

                    <!-- 删除当前模型按钮 -->
                    <el-button
                      v-if="modelStatus === 'ready'"
                      size="small"
                      type="warning"
                      plain
                      @click="deleteCurrentModel"
                      style="margin-left: 8px;"
                    >
                      <el-icon><Delete /></el-icon>
                      删除模型
                    </el-button>
                  </div>
                </div>
              </div>

              <!-- 下载进度 -->
              <div v-show="modelDownloading" class="setting-item">
                <div class="setting-left">
                  <el-icon class="setting-icon"><Timer /></el-icon>
                  <div class="setting-title">下载进度</div>
                  <div class="setting-description">{{ downloadStatusText || '准备下载...' }}</div>
                </div>
                <div class="setting-right">
                  <div class="progress-container">
                    <!-- 简化的进度条 -->
                    <el-progress
                      :percentage="downloadProgress || 0"
                      :status="downloadProgress >= 100 ? 'success' : ''"
                      :stroke-width="8"
                      :show-text="true"
                    />
                  </div>
                </div>
              </div>

              <!-- 自动加载 -->
              <div class="setting-item">
                <div class="setting-left">
                  <el-icon class="setting-icon"><Setting /></el-icon>
                  <div class="setting-title">自动加载模型</div>
                  <div class="setting-description">启动时自动加载AI模型</div>
                </div>
                <div class="setting-right">
                  <el-switch v-model="settings.aiConfig.webllm.autoLoad" />
                </div>
              </div>

              <!-- 存储管理 -->
              <div class="setting-item">
                <div class="setting-left">
                  <el-icon class="setting-icon"><FolderOpened /></el-icon>
                  <div class="setting-title">存储管理</div>
                  <div class="setting-description">管理WebLLM模型存储和缓存</div>
                </div>
                <div class="setting-right">
                  <div class="storage-info">
                    <div class="storage-stats">
                      <span class="storage-text">已用: {{ storageInfo.usedMB }}MB</span>
                      <span class="storage-text">可用: {{ storageInfo.availableMB }}MB</span>
                      <span class="storage-text">使用率: {{ storageInfo.usagePercent }}%</span>
                    </div>
                    <div class="storage-actions">
                      <el-button
                        size="small"
                        type="info"
                        plain
                        @click="refreshStorageInfo"
                      >
                        <el-icon><Refresh /></el-icon>
                        刷新
                      </el-button>
                      <el-button
                        size="small"
                        type="warning"
                        plain
                        @click="confirmClearModels"
                      >
                        <el-icon><Box /></el-icon>
                        清理模型
                      </el-button>
                      <el-button
                        size="small"
                        type="warning"
                        plain
                        @click="confirmClearWasm"
                      >
                        <el-icon><Cpu /></el-icon>
                        清理WASM
                      </el-button>
                      <el-button
                        size="small"
                        type="danger"
                        plain
                        @click="confirmClearAllCache"
                      >
                        <el-icon><Delete /></el-icon>
                        清理全部
                      </el-button>
                    </div>
                  </div>
                </div>
              </div>
              </template>
            </div>

            <!-- 云端模式配置 -->
            <div v-if="settings.aiConfig.mode === 'cloud'" class="setting-group">
              <div class="group-title">云端模式配置</div>

              <!-- 加载状态 -->
              <div v-if="aiConfigLoading" class="cloud-skeleton">
                <el-skeleton animated>
                  <template #template>
                    <div class="setting-item">
                      <div class="setting-left">
                        <el-skeleton-item variant="circle" style="width: 20px; height: 20px;" />
                        <div style="margin-left: 12px; flex: 1;">
                          <el-skeleton-item variant="text" style="width: 80px; height: 16px; margin-bottom: 4px;" />
                          <el-skeleton-item variant="text" style="width: 120px; height: 12px;" />
                        </div>
                      </div>
                      <div class="setting-right">
                        <el-skeleton-item variant="text" style="width: 140px; height: 32px;" />
                      </div>
                    </div>
                  </template>
                </el-skeleton>
              </div>

              <!-- 实际内容 -->
              <template v-else>

              <!-- API提供商选择 -->
              <div class="setting-item">
                <div class="setting-left">
                  <el-icon class="setting-icon"><Platform /></el-icon>
                  <div class="setting-title">API提供商</div>
                  <div class="setting-description">选择云端AI服务提供商</div>
                </div>
                <div class="setting-right">
                  <!-- 加载状态 -->
                  <div v-if="aiConfigLoading" class="setting-skeleton">
                    <el-skeleton animated>
                      <template #template>
                        <el-skeleton-item variant="text" style="width: 140px; height: 32px;" />
                      </template>
                    </el-skeleton>
                  </div>
                  <!-- 实际内容 -->
                  <el-select
                    v-else
                    v-model="settings.aiConfig.cloud.provider"
                    size="small"
                    style="width: 140px"
                    @change="onProviderChange"
                  >
                    <el-option
                      v-for="provider in sortedProviders"
                      :key="provider.value"
                      :value="provider.value"
                      :label="provider.label"
                    >
                      <div class="provider-option">
                        <span class="provider-label">{{ provider.label }}</span>
                        <span
                          v-if="hasApiKey(provider.value)"
                          class="provider-status-dot"
                        ></span>
                      </div>
                    </el-option>
                  </el-select>
                </div>
              </div>





              <!-- 智谱AI配置 -->
              <div v-if="settings.aiConfig.cloud.provider === 'zhipu'" class="provider-config">
                <!-- 加载状态 -->
                <div v-if="aiConfigLoading" class="provider-skeleton">
                  <el-skeleton animated>
                    <template #template>
                      <div class="setting-item">
                        <div class="setting-left">
                          <el-skeleton-item variant="circle" style="width: 20px; height: 20px;" />
                          <div style="margin-left: 12px; flex: 1;">
                            <el-skeleton-item variant="text" style="width: 80px; height: 16px; margin-bottom: 4px;" />
                            <el-skeleton-item variant="text" style="width: 120px; height: 12px;" />
                          </div>
                        </div>
                        <div class="setting-right">
                          <el-skeleton-item variant="text" style="width: 200px; height: 32px; margin-right: 8px;" />
                          <el-skeleton-item variant="text" style="width: 60px; height: 32px;" />
                        </div>
                      </div>
                    </template>
                  </el-skeleton>
                </div>
                <!-- 实际内容 -->
                <div v-else class="setting-item">
                  <div class="setting-left">
                    <el-icon class="setting-icon"><Key /></el-icon>
                    <div class="setting-title">
                      <a
                        href="https://open.bigmodel.cn/usercenter/apikeys"
                        target="_blank"
                        class="api-key-link"
                        title="点击获取智谱AI API密钥"
                      >
                        API密钥
                      </a>
                    </div>
                  </div>
                  <div class="setting-right">
                    <div class="api-key-input-group">
                      <el-input
                        v-model="settings.aiConfig.cloud.zhipu.apiKey"
                        type="password"
                        placeholder="输入智谱AI API密钥"
                        show-password
                        size="small"
                        style="width: 200px"
                        @blur="saveApiKey('zhipu')"
                      />
                      <el-button
                        size="small"
                        type="danger"
                        @click="clearApiKey('zhipu')"
                        :disabled="!hasApiKey('zhipu')"
                        style="margin-left: 8px"
                      >
                        <el-icon><Delete /></el-icon>
                        清空
                      </el-button>
                    </div>
                  </div>
                </div>
              </div>

              <!-- 通义千问配置 -->
              <div v-if="settings.aiConfig.cloud.provider === 'tongyi'" class="provider-config">
                <!-- 加载状态 -->
                <div v-if="aiConfigLoading" class="provider-skeleton">
                  <el-skeleton animated>
                    <template #template>
                      <div class="setting-item">
                        <div class="setting-left">
                          <el-skeleton-item variant="circle" style="width: 20px; height: 20px;" />
                          <div style="margin-left: 12px; flex: 1;">
                            <el-skeleton-item variant="text" style="width: 80px; height: 16px; margin-bottom: 4px;" />
                            <el-skeleton-item variant="text" style="width: 120px; height: 12px;" />
                          </div>
                        </div>
                        <div class="setting-right">
                          <el-skeleton-item variant="text" style="width: 200px; height: 32px; margin-right: 8px;" />
                          <el-skeleton-item variant="text" style="width: 60px; height: 32px;" />
                        </div>
                      </div>
                    </template>
                  </el-skeleton>
                </div>
                <!-- 实际内容 -->
                <div v-else class="setting-item">
                  <div class="setting-left">
                    <el-icon class="setting-icon"><Key /></el-icon>
                    <div class="setting-title">
                      <a
                        href="https://dashscope.console.aliyun.com/apiKey"
                        target="_blank"
                        class="api-key-link"
                        title="点击获取通义千问API密钥"
                      >
                        API密钥
                      </a>
                    </div>
                  </div>
                  <div class="setting-right">
                    <div class="api-key-input-group">
                      <el-input
                        v-model="settings.aiConfig.cloud.tongyi.apiKey"
                        type="password"
                        placeholder="输入通义千问API密钥"
                        show-password
                        size="small"
                        style="width: 200px"
                        @blur="saveApiKey('tongyi')"
                      />
                      <el-button
                        size="small"
                        type="danger"
                        @click="clearTongyiApiKey"
                        :disabled="!hasApiKey('tongyi')"
                        style="margin-left: 8px"
                      >
                        <el-icon><Delete /></el-icon>
                        清空
                      </el-button>
                    </div>
                  </div>
                </div>

              </div>







              <!-- 火山方舟配置 -->
              <div v-if="settings.aiConfig.cloud.provider === 'volcengine'" class="provider-config">
                <!-- 加载状态 -->
                <div v-if="aiConfigLoading" class="provider-skeleton">
                  <el-skeleton animated>
                    <template #template>
                      <div class="setting-item">
                        <div class="setting-left">
                          <el-skeleton-item variant="circle" style="width: 20px; height: 20px;" />
                          <div style="margin-left: 12px; flex: 1;">
                            <el-skeleton-item variant="text" style="width: 80px; height: 16px; margin-bottom: 4px;" />
                            <el-skeleton-item variant="text" style="width: 120px; height: 12px;" />
                          </div>
                        </div>
                        <div class="setting-right">
                          <el-skeleton-item variant="text" style="width: 200px; height: 32px; margin-right: 8px;" />
                          <el-skeleton-item variant="text" style="width: 60px; height: 32px;" />
                        </div>
                      </div>
                    </template>
                  </el-skeleton>
                </div>
                <!-- 实际内容 -->
                <div v-else class="setting-item">
                  <div class="setting-left">
                    <el-icon class="setting-icon"><Key /></el-icon>
                    <div class="setting-title">
                      <a
                        href="https://console.volcengine.com/ark/region:ark+cn-beijing/apiKey"
                        target="_blank"
                        class="api-key-link"
                        title="点击获取火山方舟API密钥"
                      >
                        API密钥
                      </a>
                    </div>
                  </div>
                  <div class="setting-right">
                    <div class="api-key-input-group">
                      <el-input
                        v-model="settings.aiConfig.cloud.volcengine.apiKey"
                        type="password"
                        placeholder="输入火山方舟API密钥"
                        show-password
                        size="small"
                        style="width: 200px"
                        @blur="saveApiKey('volcengine')"
                      />
                      <el-button
                        size="small"
                        type="danger"
                        @click="clearApiKey('volcengine')"
                        :disabled="!hasApiKey('volcengine')"
                        style="margin-left: 8px"
                      >
                        <el-icon><Delete /></el-icon>
                        清空
                      </el-button>
                    </div>
                  </div>
                </div>

                <div class="setting-item">
                  <div class="setting-left">
                    <el-icon class="setting-icon"><Link /></el-icon>
                    <div class="setting-title">Endpoint ID</div>
                    <div class="setting-description">
                      火山方舟推理接入点ID（必需）
                      <br>
                      <small style="color: #909399;">
                        格式：ep-xxxxxxxx，在火山方舟控制台获取
                      </small>
                      <br>
                      <small style="color: #f56c6c;">
                        火山方舟需要使用 Endpoint ID 作为模型标识符
                      </small>
                    </div>
                  </div>
                  <div class="setting-right">
                    <el-input
                      v-model="settings.aiConfig.cloud.volcengine.endpoint"
                      placeholder="ep-xxxxxxxx"
                      size="small"
                      style="width: 200px"
                      @blur="saveSettings"
                    />
                  </div>
                </div>
              </div>

              <!-- DeepSeek配置 -->
              <div v-if="settings.aiConfig.cloud.provider === 'deepseek'" class="provider-config">
                <!-- 加载状态 -->
                <div v-if="aiConfigLoading" class="provider-skeleton">
                  <el-skeleton animated>
                    <template #template>
                      <div class="setting-item">
                        <div class="setting-left">
                          <el-skeleton-item variant="circle" style="width: 20px; height: 20px;" />
                          <div style="margin-left: 12px; flex: 1;">
                            <el-skeleton-item variant="text" style="width: 80px; height: 16px; margin-bottom: 4px;" />
                            <el-skeleton-item variant="text" style="width: 120px; height: 12px;" />
                          </div>
                        </div>
                        <div class="setting-right">
                          <el-skeleton-item variant="text" style="width: 200px; height: 32px; margin-right: 8px;" />
                          <el-skeleton-item variant="text" style="width: 60px; height: 32px;" />
                        </div>
                      </div>
                    </template>
                  </el-skeleton>
                </div>
                <!-- 实际内容 -->
                <div v-else class="setting-item">
                  <div class="setting-left">
                    <el-icon class="setting-icon"><Key /></el-icon>
                    <div class="setting-title">
                      <a
                        href="https://platform.deepseek.com/api_keys"
                        target="_blank"
                        class="api-key-link"
                        title="点击获取DeepSeek API密钥"
                      >
                        API密钥
                      </a>
                    </div>
                  </div>
                  <div class="setting-right">
                    <div class="api-key-input-group">
                      <el-input
                        v-model="settings.aiConfig.cloud.deepseek.apiKey"
                        type="password"
                        placeholder="输入DeepSeek API密钥"
                        show-password
                        size="small"
                        style="width: 200px"
                        @blur="saveApiKey('deepseek')"
                      />
                      <el-button
                        size="small"
                        type="danger"
                        @click="clearApiKey('deepseek')"
                        :disabled="!hasApiKey('deepseek')"
                        style="margin-left: 8px"
                      >
                        <el-icon><Delete /></el-icon>
                        清空
                      </el-button>
                    </div>
                  </div>
                </div>
              </div>
              </template>
            </div>

            <!-- AI总结功能配置 -->
            <div v-if="settings.aiConfig.mode === 'cloud'" class="setting-group">
              <div class="group-title">AI总结功能</div>

              <!-- 加载状态 -->
              <div v-if="aiConfigLoading" class="ai-summary-skeleton">
                <el-skeleton animated>
                  <template #template>
                    <div v-for="i in 2" :key="i" class="setting-item">
                      <div class="setting-left">
                        <el-skeleton-item variant="circle" style="width: 20px; height: 20px;" />
                        <div style="margin-left: 12px; flex: 1;">
                          <el-skeleton-item variant="text" style="width: 120px; height: 16px; margin-bottom: 4px;" />
                          <el-skeleton-item variant="text" style="width: 180px; height: 12px;" />
                        </div>
                      </div>
                      <div class="setting-right">
                        <el-skeleton-item variant="text" style="width: 300px; height: 60px;" />
                      </div>
                    </div>
                  </template>
                </el-skeleton>
              </div>

              <!-- 实际内容 -->
              <template v-else>

              <!-- 系统级基础Prompt - 自动生成说明 -->
              <div class="setting-item">
                <div class="setting-left">
                  <el-icon class="setting-icon"><Setting /></el-icon>
                  <div class="setting-title">系统基础Prompt</div>
                  <div class="setting-description">自动基于宠物档案信息生成个性化prompt</div>
                </div>
                <div class="setting-right">
                  <div class="auto-prompt-info">
                    <el-tag type="success" size="small">
                      <el-icon><Check /></el-icon>
                      自动生成
                    </el-tag>
                    <div class="auto-prompt-description">
                      系统将自动读取当前宠物的档案信息（品种、年龄、性别等）生成个性化的AI分析prompt，无需手动配置。
                    </div>
                  </div>
                </div>
              </div>

              <!-- 数据传输优化设置已移至AI分析面板 -->
              <div class="setting-item">
                <div class="setting-left">
                  <el-icon class="setting-icon"><DataAnalysis /></el-icon>
                  <div class="setting-title">数据传输优化</div>
                  <div class="setting-description">数据优化配置已移至体重追踪页面的AI分析面板中</div>
                </div>
                <div class="setting-right">
                  <el-tag type="info" size="small">
                    <el-icon><InfoFilled /></el-icon>
                    在AI分析时配置
                  </el-tag>
                </div>
              </div>



              <!-- API Key缓存管理 -->
              <div class="setting-item">
                <div class="setting-left">
                  <el-icon class="setting-icon"><FolderOpened /></el-icon>
                  <div class="setting-title">API Key缓存管理</div>
                  <div class="setting-description">管理本地缓存的API密钥</div>
                </div>
                <div class="setting-right">
                  <div class="cache-management">
                    <el-button
                      size="small"
                      type="warning"
                      @click="clearAllApiKeysCache"
                      :disabled="!hasAnyApiKey"
                    >
                      <el-icon><Delete /></el-icon>
                      清空所有缓存
                    </el-button>
                    <el-button
                      size="small"
                      @click="showApiKeyStatus"
                    >
                      <el-icon><View /></el-icon>
                      查看状态
                    </el-button>
                  </div>
                </div>
              </div>

              <!-- 测试AI配置 -->
              <div class="setting-item">
                <div class="setting-left">
                  <el-icon class="setting-icon"><Connection /></el-icon>
                  <div class="setting-title">测试配置</div>
                  <div class="setting-description">测试当前AI配置是否正常工作</div>
                </div>
                <div class="setting-right">
                  <el-button
                    size="small"
                    type="primary"
                    @click="testAiConfig"
                    :loading="testingAiConfig"
                  >
                    <el-icon><CircleCheck /></el-icon>
                    测试连接
                  </el-button>
                </div>
              </div>
              </template>
            </div>

            <!-- 分析偏好设置 -->
            <div class="setting-group">
              <div class="group-title">分析偏好</div>

              <!-- 加载状态 -->
              <div v-if="aiConfigLoading" class="preferences-skeleton">
                <el-skeleton animated>
                  <template #template>
                    <div v-for="i in 4" :key="i" class="setting-item">
                      <div class="setting-left">
                        <el-skeleton-item variant="circle" style="width: 20px; height: 20px;" />
                        <div style="margin-left: 12px; flex: 1;">
                          <el-skeleton-item variant="text" style="width: 100px; height: 16px; margin-bottom: 4px;" />
                          <el-skeleton-item variant="text" style="width: 160px; height: 12px;" />
                        </div>
                      </div>
                      <div class="setting-right">
                        <el-skeleton-item variant="text" style="width: 120px; height: 32px;" />
                      </div>
                    </div>
                  </template>
                </el-skeleton>
              </div>

              <!-- 实际内容 -->
              <template v-else>

              <!-- 分析深度 -->
              <div class="setting-item">
                <div class="setting-left">
                  <el-icon class="setting-icon"><TrendCharts /></el-icon>
                  <div class="setting-title">分析深度</div>
                  <div class="setting-description">选择AI分析的详细程度</div>
                </div>
                <div class="setting-right">
                  <el-select v-model="settings.aiConfig.preferences.analysisDepth" size="small" style="width: 120px">
                    <el-option value="basic" label="基础" />
                    <el-option value="standard" label="标准" />
                    <el-option value="comprehensive" label="全面" />
                  </el-select>
                </div>
              </div>

              <!-- 品种特异性分析 -->
              <div class="setting-item">
                <div class="setting-left">
                  <el-icon class="setting-icon"><Star /></el-icon>
                  <div class="setting-title">品种特异性分析</div>
                  <div class="setting-description">基于宠物品种提供专业建议</div>
                </div>
                <div class="setting-right">
                  <el-switch v-model="settings.aiConfig.preferences.includeBreedSpecific" />
                </div>
              </div>

              <!-- 隐私模式 -->
              <div class="setting-item">
                <div class="setting-left">
                  <el-icon class="setting-icon"><Lock /></el-icon>
                  <div class="setting-title">隐私优先</div>
                  <div class="setting-description">优先使用本地AI，保护数据隐私</div>
                </div>
                <div class="setting-right">
                  <el-switch v-model="settings.aiConfig.preferences.privacyMode" />
                </div>
              </div>
              </template>
            </div>
          </div>
        </el-card>

      </div>

    <!-- 修改密码对话框 -->
    <el-dialog v-model="showChangePasswordDialog" title="修改密码" width="400px">
      <el-form :model="passwordForm" label-width="100px">
        <el-form-item label="当前密码">
          <el-input type="password" v-model="passwordForm.currentPassword" show-password></el-input>
        </el-form-item>
        <el-form-item label="新密码">
          <el-input type="password" v-model="passwordForm.newPassword" show-password></el-input>
        </el-form-item>
        <el-form-item label="确认新密码">
          <el-input type="password" v-model="passwordForm.confirmPassword" show-password></el-input>
        </el-form-item>
      </el-form>
      <template #footer>
        <span class="dialog-footer">
          <el-button @click="showChangePasswordDialog = false">取消</el-button>
          <el-button type="primary" @click="handleChangePassword">确认修改</el-button>
        </span>
      </template>
    </el-dialog>

  </div>
</template>

<script setup>
import { ref, computed, inject, onMounted, watch, nextTick } from 'vue';
import { ElMessage, ElMessageBox } from 'element-plus';
import {
  Lock, Setting, Calendar, Sunny, Bell, User, Message,
  CircleCheck, Edit, Grid, Platform, DataAnalysis, Cpu,
  Link, Box, Download, Key, TrendCharts, Star, Timer,
  ArrowDown, Refresh, View, Delete, FolderOpened, EditPen, Connection, Check, InfoFilled
} from '@element-plus/icons-vue';
import PageHeaderBar from '@/components/common/PageHeaderBar.vue';
import {
  globalSettings,
  saveSettings as saveGlobalSettings,
  loadSettings,
  loadApiKeysFromStorage,
  convertWeight,
  saveApiKeyToStorage,
  removeApiKeyFromStorage,
  clearAllApiKeys,
  getApiKeyStatus,
  getSortedProviders,
  updateProviderHistory
} from '@/utils/settings';
import { apiKeyStorage } from '@/utils/apiKeyStorage';
import DashboardBlockManager from '@/components/settings/DashboardBlockManager.vue';


const supabase = inject('supabase');
const user = ref(null);
const activeTab = ref('general');

// 使用全局设置
const settings = globalSettings;
const showChangePasswordDialog = ref(false);
const passwordForm = ref({
  currentPassword: '',
  newPassword: '',
  confirmPassword: ''
});

// AI模型下载相关状态
const modelDownloading = ref(false);
const downloadProgress = ref(0);
const downloadStatusText = ref('');

// 存储信息
const storageInfo = ref({
  usedMB: 0,
  quotaMB: 0,
  availableMB: 0,
  usagePercent: 0
});

// 页面加载状态
const loading = ref(true);
const settingsLoading = ref(true);
const aiConfigLoading = ref(true);

// AI配置测试状态
const testingAiConfig = ref(false);

// API Key状态
const apiKeyStatus = ref({});

// 计算属性：是否有任何API Key
const hasAnyApiKey = computed(() => {
  const status = apiKeyStatus.value;
  return Object.values(status).some(item => item.hasKey);
});

// 排序后的provider列表
const sortedProviders = computed(() => {
  return getSortedProviders();
});

// Provider选择变化处理
const onProviderChange = (newProvider) => {
  // 更新使用历史
  updateProviderHistory(newProvider);
  // 保存设置
  saveSettings();
};

// 删除当前模型
const deleteCurrentModel = async () => {
  try {
    const currentModel = settings.aiConfig.webllm.model;

    await ElMessageBox.confirm(
      `确定要删除模型 "${currentModel}" 吗？删除后需要重新下载才能使用。`,
      '确认删除模型',
      {
        confirmButtonText: '删除',
        cancelButtonText: '取消',
        type: 'warning',
        confirmButtonClass: 'el-button--danger'
      }
    );

    const { WebLLMService } = await import('@/services/webllmService');
    await WebLLMService.deleteModelCache(currentModel);

    ElMessage.success('模型删除成功！');

    // 重置模型状态
    modelStatus.value = 'not_downloaded';

    // 刷新存储信息
    await refreshStorageInfo();

  } catch (error) {
    if (error !== 'cancel') {
      console.error('删除模型失败:', error);
      ElMessage.error('删除模型失败：' + error.message);
    }
  }
};

// 确认清除模型缓存
const confirmClearModels = async () => {
  try {
    await ElMessageBox.confirm(
      '这将删除所有已下载的AI模型文件，但保留WASM运行时。\n\n删除后需要重新下载模型才能使用AI功能。\n\n确定要继续吗？',
      '清除模型缓存',
      {
        confirmButtonText: '确定清除',
        cancelButtonText: '取消',
        type: 'warning',
        confirmButtonClass: 'el-button--warning'
      }
    );

    const { WebLLMService } = await import('@/services/webllmService');
    await WebLLMService.clearModels();

    ElMessage.success('模型缓存已清除！');

    // 重置模型状态
    modelStatus.value = 'not_downloaded';

    // 刷新存储信息
    await refreshStorageInfo();

  } catch (error) {
    if (error !== 'cancel') {
      console.error('清除模型缓存失败:', error);
      ElMessage.error('清除模型缓存失败：' + error.message);
    }
  }
};

// 确认清除WASM缓存
const confirmClearWasm = async () => {
  try {
    await ElMessageBox.confirm(
      '这将删除WebAssembly运行时缓存，但保留已下载的模型。\n\n清除后首次使用时需要重新加载运行时。\n\n确定要继续吗？',
      '清除WASM缓存',
      {
        confirmButtonText: '确定清除',
        cancelButtonText: '取消',
        type: 'warning',
        confirmButtonClass: 'el-button--warning'
      }
    );

    const { WebLLMService } = await import('@/services/webllmService');
    await WebLLMService.clearWasm();

    ElMessage.success('WASM缓存已清除！');

    // 刷新存储信息
    await refreshStorageInfo();

  } catch (error) {
    if (error !== 'cancel') {
      console.error('清除WASM缓存失败:', error);
      ElMessage.error('清除WASM缓存失败：' + error.message);
    }
  }
};

// 确认清除全部缓存
const confirmClearAllCache = async () => {
  try {
    await ElMessageBox.confirm(
      '⚠️ 这将删除所有WebLLM相关数据！\n\n包括：模型文件、WASM运行时、配置数据等。\n\n删除后需要重新下载所有内容才能使用AI功能。\n\n确定要继续吗？',
      '危险操作：清除全部缓存',
      {
        confirmButtonText: '确定清除',
        cancelButtonText: '取消',
        type: 'error',
        confirmButtonClass: 'el-button--danger',
        dangerouslyUseHTMLString: true
      }
    );

    const { WebLLMService } = await import('@/services/webllmService');
    await WebLLMService.clearAllCache();

    ElMessage.success('所有WebLLM缓存已清除！');

    // 重置模型状态
    modelStatus.value = 'not_downloaded';

    // 刷新存储信息
    await refreshStorageInfo();

  } catch (error) {
    if (error !== 'cancel') {
      console.error('清除缓存失败:', error);
      ElMessage.error('清除缓存失败：' + error.message);
    }
  }
};

// 刷新存储信息
const refreshStorageInfo = async () => {
  try {
    const { WebLLMService } = await import('@/services/webllmService');
    const usage = await WebLLMService.getStorageUsage();
    storageInfo.value = usage;
  } catch (error) {
    console.error('获取存储信息失败:', error);
  }
};

const modelStatus = ref('not_downloaded'); // 'not_downloaded' | 'downloading' | 'ready' | 'error'

const userEmail = computed(() => user.value?.email || '未登录');

// 体重单位选项
const weightUnits = ref([
  { value: 'g', label: '克 (g)' },
  { value: 'kg', label: '千克 (kg)' },
  { value: 'lb', label: '磅 (lb)' }
]);

// 日期格式选项
const dateFormats = ref([
  { value: 'YYYY-MM-DD', label: 'YYYY-MM-DD' },
  { value: 'MM/DD/YYYY', label: 'MM/DD/YYYY' },
  { value: 'DD/MM/YYYY', label: 'DD/MM/YYYY' }
]);

// 主题选项
const themeOptions = ref([
  { value: 'light', label: '浅色模式' },
  { value: 'dark', label: '深色模式' },
  { value: 'auto', label: '跟随系统' }
]);



// 通用的设置保存函数
const saveSettings = async () => {
  try {
    const success = await saveGlobalSettings();
    if (success) {
      ElMessage.success('设置已保存！');
    } else {
      ElMessage.error('保存设置失败，请重试');
    }
  } catch (error) {
    console.error('保存设置失败:', error);
    ElMessage.error('保存设置失败，请重试');
  }
};

// 处理体重单位变化
const handleWeightUnitChange = async (newUnit) => {
  console.log('体重单位变化:', newUnit);
  await saveSettings();
};

// 处理日期格式变化
const handleDateFormatChange = async (newFormat) => {
  console.log('日期格式变化:', newFormat);
  await saveSettings();
};

// 处理主题变化
const handleThemeChange = async (newTheme) => {
  console.log('主题变化:', newTheme);
  await saveSettings();
};

// 处理通知设置变化
const handleNotificationChange = async (enabled) => {
  console.log('通知设置变化:', enabled);
  await saveSettings();
};

const handleChangePassword = async () => {
  if (passwordForm.value.newPassword !== passwordForm.value.confirmPassword) {
    alert('新密码两次输入不一致！');
    return;
  }
  if (!passwordForm.value.newPassword) {
    alert('新密码不能为空！');
    return;
  }
  // 实际项目中，修改密码需要先验证旧密码，然后调用Supabase的API

  alert('修改密码功能正在开发中！ (模拟)');
  // const { error } = await supabase.auth.updateUser({ password: passwordForm.value.newPassword })
  // if (error) {
  //   alert('修改密码失败: ' + error.message)
  // } else {
  //   alert('密码修改成功！')
  //   showChangePasswordDialog.value = false;
  // }
  showChangePasswordDialog.value = false;
  passwordForm.value = { currentPassword: '', newPassword: '', confirmPassword: '' };
};

// 获取当前用户
supabase.auth.getUser().then(({ data }) => {
  user.value = data.user;
});

supabase.auth.onAuthStateChange((_event, session) => {
  user.value = session?.user ?? null;
});

// AI模型相关方法
const getModelStatusType = () => {
  switch (modelStatus.value) {
    case 'ready': return 'success';
    case 'downloading': return 'warning';
    case 'error': return 'danger';
    default: return 'info';
  }
};

const getModelStatusText = () => {
  switch (modelStatus.value) {
    case 'ready': return '已就绪';
    case 'downloading': return '下载中';
    case 'error': return '错误';
    default: return '未下载';
  }
};

const isModelReady = () => {
  return modelStatus.value === 'ready';
};

const downloadModel = async () => {
  if (modelDownloading.value) return;

  modelDownloading.value = true;
  modelStatus.value = 'downloading';
  downloadProgress.value = 0;
  downloadStatusText.value = '正在初始化下载...';

  try {
    // 导入WebLLM服务
    const { WebLLMService } = await import('@/services/webllmService');

    // 检查设备兼容性
    const compatibility = await WebLLMService.checkDeviceCompatibility();
    if (!compatibility.compatible) {
      throw new Error(`设备不兼容: ${compatibility.webgpuReason}`);
    }

    // 创建WebLLM服务实例
    const webllmService = new WebLLMService();

    // 简化的进度回调
    webllmService.onProgress((status) => {
      console.log('📊 进度更新:', status);

      if (status.progress !== undefined) {
        downloadProgress.value = status.progress;
      }

      if (status.text) {
        downloadStatusText.value = status.text;
      }
    });

    // 初始化WebLLM服务（这会触发模型下载）
    await webllmService.initialize({
      model: settings.aiConfig.webllm.model
    });

    modelStatus.value = 'ready';
    downloadProgress.value = 100;
    downloadStatusText.value = '模型下载完成';

    ElMessage.success('AI模型下载完成！');

  } catch (error) {
    console.error('模型下载失败:', error);
    modelStatus.value = 'error';
    downloadStatusText.value = `下载失败: ${error.message}`;
    ElMessage.error(`模型下载失败: ${error.message}`);
  } finally {
    modelDownloading.value = false;

    // 3秒后清除进度信息
    setTimeout(() => {
      if (!modelDownloading.value) {
        downloadProgress.value = 0;
        downloadStatusText.value = '';
      }
    }, 3000);
  }
};

// 检查模型状态
const checkModelStatus = async () => {
  try {
    const { WebLLMService } = await import('@/services/webllmService');
    // 检查当前选择的模型
    const currentModel = settings.aiConfig.webllm.model;
    const isReady = await WebLLMService.isReady(currentModel);
    modelStatus.value = isReady ? 'ready' : 'not_downloaded';
    console.log(`模型 ${currentModel} 状态:`, modelStatus.value);
  } catch (error) {
    console.error('检查模型状态失败:', error);
    modelStatus.value = 'not_downloaded';
  }
};

// 保存所有设置
const saveAllSettings = async () => {
  try {
    await saveSettings();
    ElMessage.success('设置保存成功');
  } catch (error) {
    console.error('保存设置失败:', error);
    ElMessage.error('设置保存失败');
  }
};

// API Key管理方法
const saveApiKey = (provider) => {
  try {
    const apiKey = settings.aiConfig.cloud[provider]?.apiKey;

    if (apiKey && apiKey.trim()) {
      saveApiKeyToStorage(provider, apiKey);
      refreshApiKeyStatus();
      ElMessage.success(`${provider} API Key已保存到本地缓存`);
    }
  } catch (error) {
    console.error(`保存API Key失败:`, error);
    ElMessage.error(`保存API Key失败: ${error.message}`);
  }
};

const clearApiKey = async (provider) => {
  try {
    await ElMessageBox.confirm(
      `确定要清空 ${provider} 的API Key缓存吗？`,
      '确认清空',
      {
        confirmButtonText: '确定',
        cancelButtonText: '取消',
        type: 'warning'
      }
    );

    removeApiKeyFromStorage(provider);
    settings.aiConfig.cloud[provider].apiKey = '';
    refreshApiKeyStatus();
    ElMessage.success(`${provider} API Key缓存已清空`);
  } catch (error) {
    if (error !== 'cancel') {
      ElMessage.error(`清空API Key失败: ${error.message}`);
    }
  }
};

// 清空通义千问API Key并重置配置
const clearTongyiApiKey = async () => {
  try {
    await ElMessageBox.confirm(
      '确定要清空通义千问的API Key缓存吗？这将同时重置配置到最新版本。',
      '确认清空',
      {
        confirmButtonText: '确定',
        cancelButtonText: '取消',
        type: 'warning'
      }
    );

    // 清空API Key
    removeApiKeyFromStorage('tongyi');
    settings.aiConfig.cloud.tongyi.apiKey = '';

    // 重置配置到最新版本
    if (settings.aiConfig.cloud.tongyi) {
      settings.aiConfig.cloud.tongyi.baseUrl = '/tongyi-proxy/compatible-mode/v1';
      settings.aiConfig.cloud.tongyi.model = 'qwen-turbo';
    }

    // 保存设置
    await saveSettings();

    refreshApiKeyStatus();
    ElMessage.success('通义千问 API Key已清空，配置已重置到最新版本');
  } catch (error) {
    if (error !== 'cancel') {
      ElMessage.error(`清空API Key失败: ${error.message}`);
    }
  }
};

const clearAllApiKeysCache = async () => {
  try {
    await ElMessageBox.confirm(
      '确定要清空所有API Key缓存吗？此操作不可恢复。',
      '确认清空所有缓存',
      {
        confirmButtonText: '确定',
        cancelButtonText: '取消',
        type: 'warning'
      }
    );

    clearAllApiKeys();
    // 清空界面上的所有API Key
    const providers = ['zhipu', 'tongyi', 'volcengine', 'deepseek'];
    providers.forEach(provider => {
      if (settings.aiConfig.cloud[provider]) {
        settings.aiConfig.cloud[provider].apiKey = '';
      }
    });

    // 强制更新通义千问的baseUrl到最新配置
    if (settings.aiConfig.cloud.tongyi) {
      settings.aiConfig.cloud.tongyi.baseUrl = '/tongyi-proxy/compatible-mode/v1';
    }

    // 保存更新后的设置
    await saveSettings();

    refreshApiKeyStatus();
    ElMessage.success('所有API Key缓存已清空');
  } catch (error) {
    if (error !== 'cancel') {
      ElMessage.error(`清空缓存失败: ${error.message}`);
    }
  }
};


const hasApiKey = (provider) => {
  const hasKey = apiKeyStorage.hasApiKey(provider);
  const currentKey = settings.aiConfig.cloud[provider]?.apiKey;
  return hasKey || (currentKey && currentKey.trim() !== '');
};

const refreshApiKeyStatus = () => {
  apiKeyStatus.value = getApiKeyStatus();
};

const showApiKeyStatus = () => {
  refreshApiKeyStatus();
  const status = apiKeyStatus.value;

  let message = 'API Key缓存状态：\n\n';
  Object.entries(status).forEach(([provider, info]) => {
    const statusText = info.hasKey ? '✅ 已缓存' : '❌ 未缓存';
    const lastUsed = info.lastUsedDate ? `\n最后使用: ${info.lastUsedDate}` : '';
    message += `${provider}: ${statusText}${lastUsed}\n`;
  });

  ElMessageBox.alert(message, 'API Key状态', {
    confirmButtonText: '确定'
  });
};

// 测试AI配置
const testAiConfig = async () => {
  testingAiConfig.value = true;

  try {
    // 动态导入混合AI服务
    const { hybridAIService } = await import('@/services/hybridAiService');

    // 测试当前配置
    const result = await hybridAIService.testCurrentConfig();

    if (result.success) {
      ElMessage.success(`配置测试成功！使用${result.provider.service} (${result.provider.provider})`);
    } else {
      ElMessage.error(`配置测试失败: ${result.error}`);
    }
  } catch (error) {
    console.error('测试AI配置失败:', error);
    ElMessage.error(`测试失败: ${error.message}`);
  } finally {
    testingAiConfig.value = false;
  }
};

// 监听模型选择变化
watch(() => settings.aiConfig.webllm.model, async (newModel) => {
  if (settings.aiConfig.mode === 'webllm' && newModel) {
    console.log('模型选择变化:', newModel);
    await checkModelStatus();
  }
});

// 监听AI模式变化
watch(() => settings.aiConfig.mode, async (newMode) => {
  if (newMode === 'webllm') {
    await checkModelStatus();
  }
});

// 组件挂载时加载设置
onMounted(async () => {
  try {
    // 开始加载
    loading.value = true;
    settingsLoading.value = true;
    aiConfigLoading.value = true;

    // 加载基础设置
    await loadSettings();
    console.log('设置加载完成:', settings);

    // 基础设置和首页设置加载完成
    settingsLoading.value = false;

    // 强制重新加载API密钥
    await loadApiKeysFromStorage();
    console.log('API密钥重新加载完成');

    // 加载API Key状态
    refreshApiKeyStatus();

    // AI配置加载完成
    aiConfigLoading.value = false;

    // 验证API密钥状态
    const activeProviders = ['zhipu', 'tongyi', 'volcengine', 'deepseek'];
    console.log('API密钥状态验证完成');

    // 检查AI模型状态
    if (settings.aiConfig.mode === 'webllm') {
      await checkModelStatus();
      await refreshStorageInfo();
    }

    // 所有加载完成
    loading.value = false;
  } catch (error) {
    console.error('加载设置失败:', error);
    // 即使出错也要停止加载状态
    loading.value = false;
    settingsLoading.value = false;
    aiConfigLoading.value = false;
  }
});

</script>

<style scoped>
.settings-view {
  padding: 20px;
  background: #f8f9fa;
  min-height: 100vh;
}

.settings-list {
  display: flex;
  flex-direction: column;
  gap: 24px;
}

.settings-card {
  border-radius: 12px;
  border: none;
  box-shadow: 0 2px 12px rgba(0, 0, 0, 0.1);
  overflow: hidden;
}

.card-header {
  display: grid;
  grid-template-columns: auto 1fr;
  gap: 12px;
  padding: 4px 0;
  align-items: start;
}

.card-text-content {
  display: flex;
  flex-direction: column;
  gap: 4px;
}

.header-icon {
  font-size: 20px;
  color: #409eff;
  flex-shrink: 0;
}

.card-title {
  font-size: 16px;
  font-weight: 600;
  color: #303133;
  margin: 0;
  line-height: 1.2;
}

.card-subtitle {
  font-size: 12px;
  color: #909399;
  margin: 0;
  line-height: 1.3;
  grid-column: 1 / -1; /* 跨越整个网格 */
  margin-left: -32px; /* 与图标左对齐 */
}

.card-content {
  padding: 0;
}

/* AI配置相关样式 */
.setting-group {
  margin-top: 20px;
  padding-top: 16px;
  border-top: 1px solid var(--el-border-color-lighter);
}

.group-title {
  font-size: 14px;
  font-weight: 600;
  color: var(--el-text-color-primary);
  margin-bottom: 16px;
  padding-left: 4px;
}

.provider-config {
  margin-left: 20px;
  margin-top: 12px;
  padding-left: 16px;
  border-left: 2px solid var(--el-border-color-light);
}

.setting-description {
  font-size: 12px;
  color: var(--el-text-color-secondary);
  margin-top: 2px;
  line-height: 1.3;
}

/* AI模型下载相关样式 */
.model-status-controls {
  display: flex;
  align-items: center;
  gap: 12px;
}

.status-tag {
  font-weight: 500;
}

.download-btn {
  min-width: 80px;
}

.progress-container {
  display: flex;
  flex-direction: column;
  gap: 8px;
  min-width: 200px;
}

/* 简化的进度容器样式 */

/* 移除复杂的存储管理样式 */

/* 简化的进度样式 */
.progress-container {
  width: 100%;
}

.setting-item {
  display: flex;
  justify-content: space-between;
  align-items: center;
  padding: 16px 0;
  border-bottom: 1px solid #f0f0f0;
}

.setting-item:last-child {
  border-bottom: none;
}

.setting-left {
  display: flex;
  align-items: center;
  gap: 12px;
  flex: 1;
}

.setting-icon {
  font-size: 18px;
  color: #409eff;
  flex-shrink: 0;
}

.setting-title {
  font-size: 14px;
  font-weight: 500;
  color: #303133;
  margin: 0;
  line-height: 1.4;
}

.setting-email {
  font-size: 12px;
  color: #909399;
  margin: 4px 0 0 0;
  line-height: 1.4;
}

.setting-right {
  flex: 0 0 auto;
}

/* 平板端 (768px - 1199px) */
@media (min-width: 769px) and (max-width: 1199px) {
  .settings-view {
    padding: 18px;
  }
}

/* 移动端 (≤768px) */
@media (max-width: 768px) {
  .settings-view {
    padding: 12px;
  }

  .settings-list {
    gap: 16px;
  }

  .setting-item {
    flex-direction: column;
    align-items: flex-start;
    gap: 12px;
  }

  .setting-right {
    width: 100%;
    display: flex;
    justify-content: flex-end;
  }

  .setting-group {
    margin-top: 16px;
  }

  .group-title {
    margin-bottom: 12px;
  }

  .provider-config {
    margin-left: 16px;
  }
}

/* 小屏移动端 (≤480px) */
@media (max-width: 480px) {
  .settings-view {
    padding: 8px;
  }
}

/* 存储管理样式 */
.storage-info {
  display: flex;
  flex-direction: column;
  gap: 12px;
}

.storage-stats {
  display: flex;
  gap: 16px;
  flex-wrap: wrap;
}

.storage-text {
  font-size: 12px;
  color: #666;
  background: #f5f7fa;
  padding: 4px 8px;
  border-radius: 4px;
}

.storage-actions {
  display: flex;
  gap: 8px;
  flex-wrap: nowrap;
  align-items: center;
}

@media (max-width: 768px) {
  .storage-info {
    align-items: flex-start;
  }

  .storage-stats {
    flex-direction: column;
    gap: 8px;
  }

  .storage-actions {
    width: 100%;
    flex-wrap: wrap;
    justify-content: flex-start;
  }

  .storage-actions .el-button {
    flex: 1;
    min-width: 80px;
  }
}

/* API Key管理样式 */
.api-key-input-group {
  display: flex;
  align-items: center;
}

/* Provider选择器样式 */
.provider-option {
  display: flex;
  align-items: center;
  justify-content: space-between;
  width: 100%;
}

.provider-label {
  flex: 1;
}

.provider-status-dot {
  width: 8px;
  height: 8px;
  border-radius: 50%;
  background-color: #67c23a;
  margin-left: 8px;
  flex-shrink: 0;
}

.cache-management {
  display: flex;
  gap: 8px;
  flex-wrap: wrap;
}

.cache-management .el-button {
  flex-shrink: 0;
}

/* API密钥链接样式 */
.api-key-link {
  color: var(--el-color-primary);
  text-decoration: none;
  cursor: pointer;
  transition: color 0.3s ease;
}

.api-key-link:hover {
  color: var(--el-color-primary-light-3);
  text-decoration: underline;
}

/* 骨架屏样式 */
.settings-skeleton,
.provider-skeleton,
.webllm-skeleton,
.cloud-skeleton,
.ai-summary-skeleton,
.preferences-skeleton,
.dashboard-settings-skeleton,
.account-skeleton {
  padding: 0;
}

.setting-skeleton {
  min-height: 32px;
  display: flex;
  align-items: center;
}

.settings-skeleton .setting-item,
.provider-skeleton .setting-item,
.webllm-skeleton .setting-item,
.cloud-skeleton .setting-item,
.ai-summary-skeleton .setting-item,
.preferences-skeleton .setting-item {
  display: flex;
  justify-content: space-between;
  align-items: center;
  padding: 16px 0;
  border-bottom: 1px solid #f0f0f0;
}

/* 首页设置骨架屏 */
.dashboard-item-skeleton {
  display: flex;
  justify-content: space-between;
  align-items: center;
  padding: 16px;
  margin-bottom: 12px;
  background: var(--el-bg-color);
  border-radius: 12px;
  border: 1px solid var(--el-border-color-lighter);
}

.dashboard-item-skeleton .skeleton-left {
  display: flex;
  align-items: center;
  flex: 1;
}

.dashboard-item-skeleton .skeleton-right {
  display: flex;
  align-items: center;
  gap: 8px;
}

.skeleton-actions {
  display: flex;
  justify-content: center;
  gap: 16px;
  margin-top: 20px;
  padding: 20px;
  background: var(--el-bg-color-page);
  border-radius: 12px;
  border: 1px solid var(--el-border-color-lighter);
}

.settings-skeleton .setting-item:last-child,
.provider-skeleton .setting-item:last-child,
.webllm-skeleton .setting-item:last-child,
.cloud-skeleton .setting-item:last-child,
.ai-summary-skeleton .setting-item:last-child,
.preferences-skeleton .setting-item:last-child {
  border-bottom: none;
}

.settings-skeleton .setting-left,
.provider-skeleton .setting-left,
.webllm-skeleton .setting-left,
.cloud-skeleton .setting-left,
.ai-summary-skeleton .setting-left,
.preferences-skeleton .setting-left {
  display: flex;
  align-items: center;
  flex: 1;
}

.settings-skeleton .setting-right,
.provider-skeleton .setting-right,
.webllm-skeleton .setting-right,
.cloud-skeleton .setting-right,
.ai-summary-skeleton .setting-right,
.preferences-skeleton .setting-right {
  display: flex;
  align-items: center;
  gap: 8px;
}

/* 骨架屏动画优化 */
.el-skeleton.is-animated .el-skeleton__item::after {
  animation-duration: 1.5s;
  animation-timing-function: ease-in-out;
}

/* 确保骨架屏高度与实际内容一致 */
.provider-config {
  min-height: 80px;
}

.card-content {
  min-height: 200px;
}

.setting-group {
  min-height: 120px;
}

/* 骨架屏加载时的平滑过渡 */
.settings-skeleton,
.provider-skeleton,
.webllm-skeleton,
.cloud-skeleton,
.ai-summary-skeleton,
.preferences-skeleton,
.dashboard-settings-skeleton,
.account-skeleton {
  opacity: 0;
  animation: fadeIn 0.3s ease-in-out forwards;
}

@keyframes fadeIn {
  from {
    opacity: 0;
    transform: translateY(10px);
  }
  to {
    opacity: 1;
    transform: translateY(0);
  }
}

/* 自动prompt信息样式 */
.auto-prompt-info {
  display: flex;
  flex-direction: column;
  gap: 8px;
  max-width: 300px;
}

.auto-prompt-description {
  font-size: 12px;
  color: var(--el-text-color-regular);
  line-height: 1.4;
}

/* 数据优化设置样式 */
.optimization-settings {
  display: flex;
  flex-direction: column;
  gap: 12px;
  max-width: 300px;
}

.setting-row {
  display: flex;
  align-items: center;
  gap: 8px;
}

.setting-label {
  font-size: 13px;
  color: var(--el-text-color-regular);
  min-width: 80px;
}
</style>