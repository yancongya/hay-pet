<template>
  <div class="settings-view">
    <!-- 页面标题栏 -->
    <PageHeaderBar
      title="应用设置"
      subtitle="个性化您的 Hay!Pet 体验"
      :show-add-button="false"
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
                <el-radio-group v-model="settings.weightUnit" size="small" @change="handleWeightUnitChange">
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
                  round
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
                  <el-select v-model="settings.aiConfig.webllm.model" size="small" style="width: 200px" @change="onWebLLMModelChange">
                    <!-- 超轻量级模型组 -->
                    <el-option-group label="超轻量级 (推荐)">
                      <el-option value="qwen2.5-0.5b" label="Qwen2.5 0.5B (500MB)">
                        <div class="model-option">
                          <span class="model-name">Qwen2.5 0.5B</span>
                          <div class="model-info">
                            <span class="model-size">500MB</span>
                            <span v-if="isModelDownloaded('qwen2.5-0.5b')" class="model-status-dot"></span>
                          </div>
                        </div>
                      </el-option>
                      <el-option value="smollm2-360m" label="SmolLM2 360M (360MB)">
                        <div class="model-option">
                          <span class="model-name">SmolLM2 360M</span>
                          <div class="model-info">
                            <span class="model-size">360MB</span>
                            <span v-if="isModelDownloaded('smollm2-360m')" class="model-status-dot"></span>
                          </div>
                        </div>
                      </el-option>
                      <el-option value="qwen2-0.5b" label="Qwen2 0.5B (500MB)">
                        <div class="model-option">
                          <span class="model-name">Qwen2 0.5B</span>
                          <div class="model-info">
                            <span class="model-size">500MB</span>
                            <span v-if="isModelDownloaded('qwen2-0.5b')" class="model-status-dot"></span>
                          </div>
                        </div>
                      </el-option>
                    </el-option-group>

                    <!-- 轻量级模型组 -->
                    <el-option-group label="轻量级">
                      <el-option value="qwen2.5-1.5b" label="Qwen2.5 1.5B (1.5GB)">
                        <div class="model-option">
                          <span class="model-name">Qwen2.5 1.5B</span>
                          <div class="model-info">
                            <span class="model-size">1.5GB</span>
                            <span v-if="isModelDownloaded('qwen2.5-1.5b')" class="model-status-dot"></span>
                          </div>
                        </div>
                      </el-option>
                      <el-option value="phi-3-mini" label="Phi-3 Mini (2.4GB)">
                        <div class="model-option">
                          <span class="model-name">Phi-3 Mini</span>
                          <div class="model-info">
                            <span class="model-size">2.4GB</span>
                            <span v-if="isModelDownloaded('phi-3-mini')" class="model-status-dot"></span>
                          </div>
                        </div>
                      </el-option>
                    </el-option-group>


                  </el-select>
                </div>
              </div>

              <!-- 模型状态和下载 -->
              <div class="setting-item">
                <div class="setting-left">
                  <el-icon class="setting-icon"><Download /></el-icon>
                  <div class="setting-title">
                    模型状态
                    <!-- 存储空间警告图标 -->
                    <el-popover
                      v-if="storageInfo.availableMB < 1024"
                      placement="top"
                      :width="300"
                      trigger="hover"
                    >
                      <template #reference>
                        <el-icon class="storage-warning-icon" style="margin-left: 8px; color: #E6A23C; cursor: pointer;">
                          <Warning />
                        </el-icon>
                      </template>
                      <div class="storage-warning-content">
                        <div class="warning-title">
                          <el-icon style="color: #E6A23C; margin-right: 4px;"><Warning /></el-icon>
                          存储空间可能不足
                        </div>
                        <div class="warning-description">
                          可用空间: {{ storageInfo.availableMB }}MB<br>
                          建议选择轻量级模型或清理缓存
                        </div>
                        <div class="warning-actions" style="margin-top: 8px;">
                          <el-checkbox v-model="skipStorageCheck" size="small">
                            跳过存储空间检查（强制下载）
                          </el-checkbox>
                        </div>
                      </div>
                    </el-popover>
                  </div>
                  <div class="setting-description">当前模型的下载和加载状态</div>
                </div>
                <div class="setting-right">
                  <div class="model-status-controls">
                    <!-- 下载按钮 - 显示下载状态和进度 -->
                    <el-button
                      v-if="!isModelReady()"
                      type="primary"
                      size="small"
                      :loading="modelDownloading"
                      @click="downloadModel"
                      class="download-btn"
                    >
                      <el-icon v-if="!modelDownloading"><Download /></el-icon>
                      {{ getDownloadButtonText() }}
                    </el-button>

                    <!-- 测试连接按钮 - 模型就绪后显示 -->
                    <el-button
                      v-if="isModelReady()"
                      type="primary"
                      size="small"
                      :loading="testingWebLLMConnection"
                      @click="testWebLLMConnection"
                      class="test-btn"
                      round
                    >
                      <el-icon v-if="!testingWebLLMConnection"><Connection /></el-icon>
                      {{ getTestButtonText() }}
                    </el-button>

                    <!-- 删除模型按钮 - 模型就绪后显示 -->
                    <el-button
                      v-if="isModelReady()"
                      size="small"
                      type="danger"
                      plain
                      @click="deleteCurrentModel"
                      style="margin-left: 8px;"
                      round
                    >
                      <el-icon><Delete /></el-icon>
                      删除模型
                    </el-button>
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

              <!-- 存储管理（紧凑版） -->
              <div class="setting-item">
                <div class="setting-left">
                  <el-icon class="setting-icon"><FolderOpened /></el-icon>
                  <div class="setting-title">存储管理</div>
                  <div class="setting-description">管理WebLLM存储数据</div>
                </div>
                <div class="setting-right">
                  <div class="compact-storage-info">
                    <!-- 简化的存储概览 -->
                    <div class="storage-summary">
                      <el-popover
                        placement="top"
                        :width="300"
                        trigger="hover"
                        :content="`总存储: ${storageInfo.usedMB}MB / ${storageInfo.totalMB}MB\n使用率: ${storageInfo.usagePercent}%\nWebLLM数据库: ${storageInfo.webllmDatabaseCount || 0}个\nWebLLM缓存: ${storageInfo.webllmCacheCount || 0}个`"
                      >
                        <template #reference>
                          <div class="storage-summary-content">
                            <span class="summary-text">可用: {{ storageInfo.availableMB }}MB</span>
                            <span class="summary-divider">|</span>
                            <span class="summary-text">WebLLM: {{ (storageInfo.webllmDatabaseCount || 0) + (storageInfo.webllmCacheCount || 0) }}项</span>
                            <el-icon class="info-icon"><InfoFilled /></el-icon>
                          </div>
                        </template>
                        <div class="storage-detail-popover">
                          <div class="detail-section">
                            <h4>存储使用情况</h4>
                            <div class="detail-item">
                              <span>总存储:</span>
                              <span>{{ storageInfo.usedMB }}MB / {{ storageInfo.totalMB }}MB</span>
                            </div>
                            <div class="detail-item">
                              <span>可用空间:</span>
                              <span>{{ storageInfo.availableMB }}MB</span>
                            </div>
                            <div class="detail-item">
                              <span>使用率:</span>
                              <span>{{ storageInfo.usagePercent }}%</span>
                            </div>
                          </div>
                          <div class="detail-section">
                            <h4>WebLLM数据</h4>
                            <div class="detail-item">
                              <span>数据库:</span>
                              <span>{{ storageInfo.webllmDatabaseCount || 0 }}个</span>
                            </div>
                            <div class="detail-item">
                              <span>缓存:</span>
                              <span>{{ storageInfo.webllmCacheCount || 0 }}个</span>
                            </div>
                          </div>
                        </div>
                      </el-popover>
                    </div>

                    <!-- 紧凑的操作按钮 -->
                    <div class="compact-storage-actions">
                      <el-button
                        size="small"
                        type="info"
                        @click="refreshStorageInfo"
                        :loading="refreshingStorage"
                        plain
                        round
                      >
                        <el-icon><Refresh /></el-icon>
                        刷新
                      </el-button>

                      <el-popover
                        placement="bottom"
                        :width="400"
                        trigger="click"
                        v-model:visible="showAnalysisPopover"
                      >
                        <template #reference>
                          <el-button
                            size="small"
                            type="primary"
                            @click="analyzeStorageData"
                            :loading="analyzingStorage"
                            round
                          >
                            <el-icon><DataAnalysis /></el-icon>
                            分析
                          </el-button>
                        </template>
                        <div class="analysis-popover">
                          <div class="popover-header">
                            <h4>存储分析结果</h4>
                            <div class="analysis-status">{{ clearingStatus }}</div>
                          </div>
                          <div class="analysis-logs" v-if="clearingLogs.length > 0">
                            <div v-for="(log, index) in clearingLogs" :key="index" class="analysis-log-item">
                              {{ log }}
                            </div>
                          </div>
                        </div>
                      </el-popover>

                      <el-button
                        size="small"
                        type="danger"
                        @click="clearWebLLMCache"
                        :loading="clearingWebLLMCache"
                        plain
                        round
                      >
                        <el-icon><Delete /></el-icon>
                        清理
                      </el-button>

                      <el-popover
                        placement="bottom"
                        :width="400"
                        trigger="click"
                        v-model:visible="showClearingPopover"
                      >
                        <template #reference>
                          <el-button
                            size="small"
                            type="danger"
                            @click="forceClearAllCacheWithPopover"
                            :loading="clearingWebLLMCache"
                          >
                            强制清理
                          </el-button>
                        </template>
                        <div class="clearing-popover">
                          <div class="popover-header">
                            <h4>强制清理进度</h4>
                            <div class="clearing-status-text">{{ clearingStatus }}</div>
                          </div>
                          <div class="clearing-logs-container" v-if="clearingLogs.length > 0">
                            <div v-for="(log, index) in clearingLogs" :key="index" class="clearing-log-item">
                              {{ log }}
                            </div>
                          </div>
                        </div>
                      </el-popover>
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
                        <div class="provider-indicators">
                          <!-- 思考过程指示器 -->
                          <el-tooltip
                            v-if="provider.value === 'deepseek' && settings.aiConfig.cloud.deepseek?.showThinking"
                            content="已启用思考过程显示"
                            placement="top"
                          >
                            <el-icon class="thinking-indicator">
                              <Star />
                            </el-icon>
                          </el-tooltip>
                          <!-- API密钥状态指示器 -->
                          <span
                            v-if="hasApiKey(provider.value)"
                            class="provider-status-dot"
                          ></span>
                        </div>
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
                        type="primary"
                        @click="testAiConfig"
                        :loading="testingAiConfig"
                        :disabled="settings.aiConfig.cloud.provider !== 'zhipu' || !hasApiKey('zhipu')"
                        style="margin-left: 8px"
                        round
                      >
                        <el-icon><CircleCheck /></el-icon>
                        {{ testingAiConfig ? '测试中...' : '测试' }}
                      </el-button>
                      <el-button
                        size="small"
                        type="danger"
                        @click="clearApiKey('zhipu')"
                        :disabled="!hasApiKey('zhipu')"
                        style="margin-left: 8px"
                        plain
                        round
                      >
                        <el-icon><Delete /></el-icon>
                        清空
                      </el-button>
                      <el-button
                        size="small"
                        type="info"
                        @click="clearCurrentProviderCache('zhipu')"
                        :disabled="!hasApiKey('zhipu')"
                        style="margin-left: 8px"
                        plain
                        round
                      >
                        <el-icon><Refresh /></el-icon>
                        清除缓存
                      </el-button>
                    </div>
                  </div>
                </div>

                <!-- 智谱AI模型选择 -->
                <div class="setting-item">
                  <div class="setting-left">
                    <el-icon class="setting-icon"><Box /></el-icon>
                    <div class="setting-title">模型选择</div>
                    <div class="setting-description">选择智谱AI模型</div>
                  </div>
                  <div class="setting-right">
                    <el-select
                      v-model="settings.aiConfig.cloud.zhipu.model"
                      size="small"
                      style="width: 200px"
                      @change="saveSettings"
                      :disabled="settings.aiConfig.cloud.provider !== 'zhipu'"
                    >
                      <el-option
                        v-for="model in getAvailableModels('zhipu')"
                        :key="model.value"
                        :value="model.value"
                        :label="model.label"
                      >
                        <div style="display: flex; justify-content: space-between; align-items: center;">
                          <span>{{ model.label }}</span>
                          <el-tag v-if="model.description" size="small" type="info" style="margin-left: 8px;">
                            {{ model.description }}
                          </el-tag>
                        </div>
                      </el-option>
                    </el-select>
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
                        type="primary"
                        @click="testAiConfig"
                        :loading="testingAiConfig"
                        :disabled="settings.aiConfig.cloud.provider !== 'tongyi' || !hasApiKey('tongyi')"
                        style="margin-left: 8px"
                        round
                      >
                        <el-icon><CircleCheck /></el-icon>
                        {{ testingAiConfig ? '测试中...' : '测试' }}
                      </el-button>
                      <el-button
                        size="small"
                        type="danger"
                        @click="clearTongyiApiKey"
                        :disabled="!hasApiKey('tongyi')"
                        style="margin-left: 8px"
                        plain
                        round
                      >
                        <el-icon><Delete /></el-icon>
                        清空
                      </el-button>
                      <el-button
                        size="small"
                        type="info"
                        @click="clearCurrentProviderCache('tongyi')"
                        :disabled="!hasApiKey('tongyi')"
                        style="margin-left: 8px"
                        plain
                        round
                      >
                        <el-icon><Refresh /></el-icon>
                        清除缓存
                      </el-button>
                    </div>
                  </div>
                </div>

                <!-- 通义千问模型选择 -->
                <div class="setting-item">
                  <div class="setting-left">
                    <el-icon class="setting-icon"><Box /></el-icon>
                    <div class="setting-title">模型选择</div>
                    <div class="setting-description">选择通义千问模型</div>
                  </div>
                  <div class="setting-right">
                    <el-select
                      v-model="settings.aiConfig.cloud.tongyi.model"
                      size="small"
                      style="width: 200px"
                      @change="saveSettings"
                      :disabled="settings.aiConfig.cloud.provider !== 'tongyi'"
                    >
                      <el-option
                        v-for="model in getAvailableModels('tongyi')"
                        :key="model.value"
                        :value="model.value"
                        :label="model.label"
                      >
                        <div style="display: flex; justify-content: space-between; align-items: center;">
                          <span>{{ model.label }}</span>
                          <el-tag v-if="model.description" size="small" type="info" style="margin-left: 8px;">
                            {{ model.description }}
                          </el-tag>
                        </div>
                      </el-option>
                    </el-select>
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
                        type="primary"
                        @click="testAiConfig"
                        :loading="testingAiConfig"
                        :disabled="settings.aiConfig.cloud.provider !== 'volcengine' || !hasApiKey('volcengine')"
                        style="margin-left: 8px"
                        round
                      >
                        <el-icon><CircleCheck /></el-icon>
                        {{ testingAiConfig ? '测试中...' : '测试' }}
                      </el-button>
                      <el-button
                        size="small"
                        type="danger"
                        @click="clearApiKey('volcengine')"
                        :disabled="!hasApiKey('volcengine')"
                        style="margin-left: 8px"
                        plain
                        round
                      >
                        <el-icon><Delete /></el-icon>
                        清空
                      </el-button>
                      <el-button
                        size="small"
                        type="info"
                        @click="clearCurrentProviderCache('volcengine')"
                        :disabled="!hasApiKey('volcengine')"
                        style="margin-left: 8px"
                        plain
                        round
                      >
                        <el-icon><Refresh /></el-icon>
                        清除缓存
                      </el-button>
                    </div>
                  </div>
                </div>

                <!-- 火山方舟模型选择 -->
                <div class="setting-item">
                  <div class="setting-left">
                    <el-icon class="setting-icon"><Box /></el-icon>
                    <div class="setting-title">模型选择</div>
                    <div class="setting-description">选择火山方舟模型（参考）</div>
                  </div>
                  <div class="setting-right">
                    <el-select
                      v-model="settings.aiConfig.cloud.volcengine.model"
                      size="small"
                      style="width: 200px"
                      @change="saveSettings"
                      :disabled="settings.aiConfig.cloud.provider !== 'volcengine'"
                    >
                      <el-option
                        v-for="model in getAvailableModels('volcengine')"
                        :key="model.value"
                        :value="model.value"
                        :label="model.label"
                      >
                        <div style="display: flex; justify-content: space-between; align-items: center;">
                          <span>{{ model.label }}</span>
                          <el-tag v-if="model.description" size="small" type="info" style="margin-left: 8px;">
                            {{ model.description }}
                          </el-tag>
                        </div>
                      </el-option>
                    </el-select>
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
                        type="primary"
                        @click="testAiConfig"
                        :loading="testingAiConfig"
                        :disabled="settings.aiConfig.cloud.provider !== 'deepseek' || !hasApiKey('deepseek')"
                        style="margin-left: 8px"
                        round
                      >
                        <el-icon><CircleCheck /></el-icon>
                        {{ testingAiConfig ? '测试中...' : '测试' }}
                      </el-button>
                      <el-button
                        size="small"
                        type="danger"
                        @click="clearApiKey('deepseek')"
                        :disabled="!hasApiKey('deepseek')"
                        style="margin-left: 8px"
                        plain
                        round
                      >
                        <el-icon><Delete /></el-icon>
                        清空
                      </el-button>
                      <el-button
                        size="small"
                        type="info"
                        @click="clearCurrentProviderCache('deepseek')"
                        :disabled="!hasApiKey('deepseek')"
                        style="margin-left: 8px"
                        plain
                        round
                      >
                        <el-icon><Refresh /></el-icon>
                        清除缓存
                      </el-button>
                    </div>
                  </div>
                </div>

                <!-- DeepSeek模型选择 -->
                <div class="setting-item">
                  <div class="setting-left">
                    <el-icon class="setting-icon"><Box /></el-icon>
                    <div class="setting-title">模型选择</div>
                    <div class="setting-description">选择DeepSeek AI模型</div>
                  </div>
                  <div class="setting-right">
                    <el-select
                      v-model="settings.aiConfig.cloud.deepseek.model"
                      size="small"
                      style="width: 200px"
                      @change="saveSettings"
                      :disabled="settings.aiConfig.cloud.provider !== 'deepseek'"
                    >
                      <el-option
                        v-for="model in getAvailableModels('deepseek')"
                        :key="model.value"
                        :value="model.value"
                        :label="model.label"
                      >
                        <div style="display: flex; justify-content: space-between; align-items: center;">
                          <span>{{ model.label }}</span>
                          <el-tag v-if="model.description" size="small" type="info" style="margin-left: 8px;">
                            {{ model.description }}
                          </el-tag>
                        </div>
                      </el-option>
                    </el-select>
                  </div>
                </div>

                <!-- DeepSeek思考过程开关 -->
                <div class="setting-item">
                  <div class="setting-left">
                    <el-icon class="setting-icon"><View /></el-icon>
                    <div class="setting-title">显示思考过程</div>
                    <div class="setting-description">
                      {{ isDeepSeekThinkingSupported ?
                        '显示DeepSeek-Reasoner模型的推理步骤和思考过程' :
                        '开启后将自动切换到DeepSeek-Reasoner模型以支持思考过程'
                      }}
                    </div>
                  </div>
                  <div class="setting-right">
                    <el-switch
                      v-model="settings.aiConfig.cloud.deepseek.showThinking"
                      @change="handleThinkingSwitchChange"
                      :disabled="isThinkingSwitchDisabled"
                    />
                  </div>
                </div>
              </div>
              </template>
            </div>




          </div>
        </el-card>

        <!-- 存储配置卡片 -->
        <StorageSettings />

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
          <el-button @click="showChangePasswordDialog = false" round>取消</el-button>
          <el-button type="primary" @click="handleChangePassword" round>确认修改</el-button>
        </span>
      </template>
    </el-dialog>

    <!-- Prompt预览对话框 -->
    <el-dialog
      v-model="showPromptDialog"
      title="基础Prompt预览"
      width="800px"
      :close-on-click-modal="false"
    >
      <div v-if="promptPreview" class="prompt-preview-content">
        <div class="prompt-section">
          <h4 class="prompt-section-title">
            <el-icon><Setting /></el-icon>
            系统Prompt (基于宠物档案)
          </h4>
          <div class="prompt-text">{{ promptPreview.systemPrompt }}</div>
        </div>

        <div class="prompt-section">
          <h4 class="prompt-section-title">
            <el-icon><Message /></el-icon>
            用户Prompt (示例)
          </h4>
          <div class="prompt-text">{{ promptPreview.userPrompt }}</div>
        </div>

        <div class="prompt-stats">
          <el-tag type="info">总长度: {{ promptPreview.combinedLength }} 字符</el-tag>
          <el-tag type="success" style="margin-left: 8px">
            基于宠物: {{ promptPreview.petName || '未知' }}
          </el-tag>
        </div>
      </div>

      <template #footer>
        <div class="dialog-footer">
          <el-button @click="showPromptDialog = false" round>关闭</el-button>
          <el-button type="primary" @click="copyPromptToClipboard" round>
            <el-icon><CopyDocument /></el-icon>
            复制系统Prompt
          </el-button>
        </div>
      </template>
    </el-dialog>

  </div>
</template>

<script setup>
import { ref, computed, inject, onMounted, watch, nextTick } from 'vue';
import { ElMessage, ElMessageBox, ElLoading } from 'element-plus';
import {
  Lock, Setting, Calendar, Sunny, Bell, User, Message,
  CircleCheck, Edit, Grid, Platform, DataAnalysis, Cpu,
  Link, Box, Download, Key, TrendCharts, Star, Timer,
  ArrowDown, Refresh, View, Delete, FolderOpened, EditPen, Connection, Check, InfoFilled, Tools, Search, CopyDocument, Warning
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
import StorageSettings from '@/components/settings/StorageSettings.vue';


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

// 存储信息（增强版）
const storageInfo = ref({
  usedMB: 0,
  quotaMB: 0,
  availableMB: 0,
  usagePercent: 0,
  webllmUsed: 0,
  webllmUsedMB: 0,
  webllmModels: [],
  webllmDatabases: [],
  webllmCaches: [],
  indexedDBDatabases: [],
  cacheStorages: [],
  webllmDatabaseCount: 0,
  webllmCacheCount: 0
});

const refreshingStorage = ref(false);
const clearingWebLLMCache = ref(false);
const diagnosing = ref(false);
const fixingStorage = ref(false);

// 清理日志和状态
const clearingLogs = ref([]);
const clearingStatus = ref('');
const showClearingLogs = ref(false);
const analyzingStorage = ref(false);

// 弹出框控制
const showAnalysisPopover = ref(false);
const showClearingPopover = ref(false);

// WebLLM模型下载状态跟踪
const downloadedModels = ref(new Set());

// Prompt生成预览
const promptGenerating = ref(false);
const showPromptDialog = ref(false);
const promptPreview = ref(null);

// 页面加载状态
const loading = ref(true);
const settingsLoading = ref(true);
const aiConfigLoading = ref(true);

// AI配置测试状态
const testingAiConfig = ref(false);

// WebLLM测试状态
const testingWebLLMConnection = ref(false);
const webllmTestStatus = ref(''); // 测试状态文本

// 存储空间检查选项
const skipStorageCheck = ref(false);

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

// 当前宠物信息
const currentPetInfo = computed(() => {
  if (!globalSettings.currentPetId) {
    return null;
  }

  return globalSettings.pets?.find(pet => pet.id === globalSettings.currentPetId) || null;
});

// Provider选择变化处理
const onProviderChange = (newProvider) => {
  // 更新使用历史
  updateProviderHistory(newProvider);
  // 保存设置
  saveSettings();
};

// 获取可用模型列表
const getAvailableModels = (providerKey) => {
  return settings.aiConfig?.supportedModels?.[providerKey] || [];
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

// 清理WebLLM缓存（不删除全部）
const clearWebLLMCache = async () => {
  clearingWebLLMCache.value = true;
  try {
    await ElMessageBox.confirm(
      '这将清理WebLLM相关的缓存数据，可能有助于解决下载问题。\n\n清理后需要重新下载模型。\n\n确定要继续吗？',
      '清理WebLLM缓存',
      {
        confirmButtonText: '确定清理',
        cancelButtonText: '取消',
        type: 'warning'
      }
    );

    const { WebLLMService } = await import('@/services/webllmService');

    // 创建WebLLM服务实例来调用实例方法
    const webllmService = new WebLLMService();
    await webllmService.clearModelCache();

    ElMessage.success('WebLLM缓存已清理！');

    // 重置模型状态
    modelStatus.value = 'not_downloaded';

    // 清理下载状态
    downloadedModels.value.clear();
    localStorage.removeItem('webllm_downloaded_models');

    // 刷新存储信息
    await refreshStorageInfo();
  } catch (error) {
    if (error !== 'cancel') {
      console.error('清理WebLLM缓存失败:', error);
      ElMessage.error('清理缓存失败: ' + error.message);
    }
  } finally {
    clearingWebLLMCache.value = false;
  }
};

// 强制清理所有缓存（基于storage-explorer.html）
const forceClearAllCache = async () => {
  try {
    await ElMessageBox.confirm(
      '💥 这将强制清理所有可能的WebLLM缓存！\n\n包括所有包含model、cache、wasm等关键词的缓存。\n\n确定要继续吗？',
      '强制清理所有缓存',
      {
        confirmButtonText: '强制清理',
        cancelButtonText: '取消',
        type: 'warning'
      }
    );

    clearingWebLLMCache.value = true;
    clearingLogs.value = [];
    showClearingLogs.value = true;
    clearingStatus.value = '正在强制清理所有缓存...';

    let totalCleared = 0;

    // 1. 清理所有可疑的Cache Storage
    clearingLogs.value.push('🧹 清理Cache Storage...');
    if ('caches' in window) {
      const cacheNames = await caches.keys();
      for (const cacheName of cacheNames) {
        const lowerName = cacheName.toLowerCase();
        if (lowerName.includes('webllm') ||
            lowerName.includes('mlc') ||
            lowerName.includes('tvmjs') ||
            lowerName.includes('wasm') ||
            lowerName.includes('model') ||
            lowerName.includes('config') ||
            lowerName.includes('cache')) {
          clearingLogs.value.push(`🗑️ 删除缓存: ${cacheName}`);
          try {
            await caches.delete(cacheName);
            totalCleared++;
          } catch (error) {
            clearingLogs.value.push(`⚠️ 删除缓存 ${cacheName} 失败: ${error.message}`);
          }
        }
      }
    }

    // 2. 清理所有可疑的IndexedDB
    clearingLogs.value.push('🧹 清理IndexedDB...');
    if ('indexedDB' in window) {
      const databases = await indexedDB.databases();
      for (const db of databases) {
        if (db.name) {
          const lowerName = db.name.toLowerCase();
          if (lowerName.includes('webllm') ||
              lowerName.includes('mlc') ||
              lowerName.includes('tvmjs') ||
              lowerName.includes('wasm') ||
              lowerName.includes('model') ||
              lowerName.includes('cache')) {
            clearingLogs.value.push(`🗑️ 删除数据库: ${db.name}`);
            try {
              indexedDB.deleteDatabase(db.name);
              totalCleared++;
            } catch (error) {
              clearingLogs.value.push(`⚠️ 删除 ${db.name} 失败: ${error.message}`);
            }
          }
        }
      }
    }

    // 3. 清理LocalStorage
    clearingLogs.value.push('🧹 清理LocalStorage...');
    const keysToRemove = [];
    for (let i = 0; i < localStorage.length; i++) {
      const key = localStorage.key(i);
      if (key) {
        const lowerKey = key.toLowerCase();
        if (lowerKey.includes('webllm') ||
            lowerKey.includes('mlc') ||
            lowerKey.includes('tvmjs')) {
          keysToRemove.push(key);
        }
      }
    }

    for (const key of keysToRemove) {
      clearingLogs.value.push(`🗑️ 删除LocalStorage: ${key}`);
      localStorage.removeItem(key);
      totalCleared++;
    }

    clearingLogs.value.push(`✅ 强制清理完成，共清理 ${totalCleared} 项`);
    clearingStatus.value = '✅ 强制清理成功';
    ElMessage.success('强制清理成功！');

    // 重置模型状态
    modelStatus.value = 'not_downloaded';

    // 清理下载状态
    downloadedModels.value.clear();
    localStorage.removeItem('webllm_downloaded_models');

    // 刷新存储信息
    await refreshStorageInfo();

  } catch (error) {
    if (error !== 'cancel') {
      console.error('强制清理失败:', error);
      clearingStatus.value = '❌ 强制清理失败: ' + error.message;
      clearingLogs.value.push('❌ 强制清理失败: ' + error.message);
      ElMessage.error('强制清理失败: ' + error.message);
    }
  } finally {
    clearingWebLLMCache.value = false;
  }
};

// 带弹出框的强制清理
const forceClearAllCacheWithPopover = async () => {
  showClearingPopover.value = true;
  await forceClearAllCache();
};

// 检查模型是否已下载
const isModelDownloaded = (modelKey) => {
  return downloadedModels.value.has(modelKey);
};

// WebLLM模型选择变化处理
const onWebLLMModelChange = (modelKey) => {
  console.log('WebLLM模型选择变化:', modelKey);
  // 保存到localStorage
  localStorage.setItem('webllm_selected_model', modelKey);
};

// 加载WebLLM本地数据
const loadWebLLMLocalData = () => {
  try {
    // 加载已下载的模型列表
    const savedDownloadedModels = localStorage.getItem('webllm_downloaded_models');
    if (savedDownloadedModels) {
      const modelsArray = JSON.parse(savedDownloadedModels);
      downloadedModels.value = new Set(modelsArray);
      console.log('已加载下载的模型列表:', modelsArray);
    }

    // 加载上次选择的模型
    const savedSelectedModel = localStorage.getItem('webllm_selected_model');
    if (savedSelectedModel && settings.aiConfig.webllm.model !== savedSelectedModel) {
      settings.aiConfig.webllm.model = savedSelectedModel;
      console.log('已恢复选择的模型:', savedSelectedModel);
    }
  } catch (error) {
    console.error('加载WebLLM本地数据失败:', error);
  }
};

// 生成Prompt预览
const generatePromptPreview = async () => {
  promptGenerating.value = true;

  try {
    // 动态导入PetAnalysisPromptGenerator
    const { PetAnalysisPromptGenerator } = await import('@/utils/petAnalysisPrompts');

    let systemPrompt;
    let petName = '未选择宠物';

    if (currentPetInfo.value) {
      // 有宠物信息时生成个性化prompt
      systemPrompt = PetAnalysisPromptGenerator.generatePetProfileSystemPrompt(currentPetInfo.value);
      petName = currentPetInfo.value.name;
    } else {
      // 没有宠物信息时生成通用prompt
      systemPrompt = `你是一位专业的宠物健康顾问和营养师，具有丰富的宠物护理经验。

请基于提供的宠物信息和数据，提供专业、准确、实用的健康分析和建议。

分析要求：
1. 基于科学的宠物营养学和兽医学知识
2. 考虑不同品种、年龄、体型的特殊需求
3. 提供具体可行的建议和改善方案
4. 如有健康风险，及时提醒就医

请以专业但易懂的方式回答，帮助宠物主人更好地照顾他们的宠物。`;

      ElMessage.info('当前未选择宠物，生成通用系统Prompt');
    }

    promptPreview.value = {
      systemPrompt,
      userPrompt: '这是一个示例用户prompt，实际使用时会根据具体的分析需求（如体重分析、健康评估等）生成相应的用户prompt。',
      combinedLength: systemPrompt.length + 150,
      petName
    };

    showPromptDialog.value = true;
    ElMessage.success(`Prompt生成成功，长度: ${promptPreview.value.combinedLength}字符`);
  } catch (error) {
    console.error('Prompt生成失败:', error);
    ElMessage.error(`Prompt生成失败: ${error.message}`);
  } finally {
    promptGenerating.value = false;
  }
};

// 复制Prompt到剪贴板
const copyPromptToClipboard = async () => {
  if (!promptPreview.value) return;

  try {
    await navigator.clipboard.writeText(promptPreview.value.systemPrompt);
    ElMessage.success('系统Prompt已复制到剪贴板');
  } catch (error) {
    console.error('复制失败:', error);
    ElMessage.error('复制失败，请手动复制');
  }
};

// 分析存储数据
const analyzeStorageData = async () => {
  analyzingStorage.value = true;
  clearingLogs.value = [];
  showAnalysisPopover.value = true;
  clearingStatus.value = '正在分析存储数据...';

  try {
    // 分析IndexedDB
    clearingLogs.value.push('🔍 分析IndexedDB数据库...');
    const databases = await indexedDB.databases();
    clearingLogs.value.push(`📊 找到 ${databases.length} 个数据库：`);

    let webllmDbCount = 0;
    for (const db of databases) {
      const isWebLLM = db.name && (
        db.name.includes('webllm') ||
        db.name.includes('mlc') ||
        db.name.includes('tvmjs')
      );

      if (isWebLLM) {
        webllmDbCount++;
        clearingLogs.value.push(`🎯 ${db.name} (版本: ${db.version || 'unknown'})`);
      } else {
        clearingLogs.value.push(`📁 ${db.name} (版本: ${db.version || 'unknown'})`);
      }
    }

    // 分析Cache Storage
    clearingLogs.value.push('🔍 分析Cache Storage...');
    const cacheNames = await caches.keys();
    clearingLogs.value.push(`📊 找到 ${cacheNames.length} 个缓存：`);

    let webllmCacheCount = 0;
    for (const cacheName of cacheNames) {
      const isWebLLM = cacheName.includes('webllm') ||
                     cacheName.includes('mlc') ||
                     cacheName.includes('tvmjs');

      if (isWebLLM) {
        webllmCacheCount++;
        clearingLogs.value.push(`🎯 ${cacheName}`);
      } else {
        clearingLogs.value.push(`📁 ${cacheName}`);
      }
    }

    clearingLogs.value.push(`✅ 分析完成: 找到 ${webllmDbCount} 个WebLLM数据库, ${webllmCacheCount} 个WebLLM缓存`);
    clearingStatus.value = '✅ 分析完成';

  } catch (error) {
    console.error('分析存储数据失败:', error);
    clearingStatus.value = '❌ 分析失败: ' + error.message;
    clearingLogs.value.push('❌ 分析失败: ' + error.message);
  } finally {
    analyzingStorage.value = false;
  }
};

// 存储诊断
const diagnoseStorage = async () => {
  diagnosing.value = true;
  try {
    const { WebLLMService } = await import('@/services/webllmService');

    // 获取详细的存储信息
    const usage = await WebLLMService.getStorageUsage();

    // 检查浏览器兼容性
    const compatibility = await WebLLMService.checkDeviceCompatibility();

    // 生成诊断报告
    let report = '📊 存储诊断报告\n\n';

    // 基本信息
    report += `🔧 浏览器兼容性:\n`;
    report += `  WebGPU: ${compatibility.webgpu ? '✅ 支持' : '❌ 不支持'}\n`;
    report += `  SharedArrayBuffer: ${compatibility.sharedArrayBuffer ? '✅ 支持' : '❌ 不支持'}\n`;
    report += `  总体兼容: ${compatibility.compatible ? '✅ 兼容' : '❌ 不兼容'}\n\n`;

    // 存储信息
    report += `💾 存储空间:\n`;
    report += `  总配额: ${usage.quotaMB}MB\n`;
    report += `  已使用: ${usage.usedMB}MB\n`;
    report += `  可用空间: ${usage.availableMB}MB\n`;
    report += `  使用率: ${usage.usagePercent}%\n\n`;

    // WebLLM特定存储
    report += `🤖 WebLLM存储:\n`;
    report += `  WebLLM使用: ${usage.webllmUsedMB}MB\n`;
    report += `  已缓存模型: ${usage.webllmModels?.filter(m => m.cached).length || 0}个\n`;
    report += `  数据库数量: ${usage.webllmDatabases?.length || 0}个\n\n`;

    // 建议
    report += `💡 建议:\n`;
    if (usage.availableMB < 2048) {
      report += `  ⚠️ 可用空间不足，建议清理浏览器缓存或释放磁盘空间\n`;
    }
    if (!compatibility.compatible) {
      report += `  ⚠️ 浏览器不兼容WebLLM，请使用Chrome/Edge等支持WebGPU的浏览器\n`;
    }
    if (usage.availableMB >= 2048 && compatibility.compatible) {
      report += `  ✅ 存储和兼容性检查通过，可以正常使用WebLLM\n`;
    }

    // 显示诊断结果
    await ElMessageBox.alert(report, '存储诊断报告', {
      confirmButtonText: '确定',
      type: 'info'
    });

  } catch (error) {
    console.error('存储诊断失败:', error);
    ElMessage.error('存储诊断失败: ' + error.message);
  } finally {
    diagnosing.value = false;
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

// 一键释放存储空间
const quickFixStorage = async () => {
  fixingStorage.value = true;
  try {
    const { WebLLMService } = await import('@/services/webllmService');

    // 显示进度提示
    const loadingInstance = ElLoading.service({
      lock: true,
      text: '正在释放存储空间...',
      background: 'rgba(0, 0, 0, 0.7)'
    });

    try {
      // 1. 清理WebLLM缓存
      const webllmService = new WebLLMService();
      await webllmService.clearModelCache();
      loadingInstance.text = '清理WebLLM缓存完成，继续清理其他缓存...';

      // 2. 清理浏览器缓存
      if ('caches' in window) {
        const cacheNames = await caches.keys();
        for (const cacheName of cacheNames) {
          await caches.delete(cacheName);
        }
      }
      loadingInstance.text = '清理浏览器缓存完成，检查存储空间...';

      // 3. 刷新存储信息
      await refreshStorageInfo();

      loadingInstance.close();

      // 检查释放效果
      if (storageInfo.value.availableMB >= 2048) {
        ElMessage.success(`✅ 存储空间释放成功！可用空间: ${storageInfo.value.availableMB}MB`);
      } else {
        ElMessage.warning(`⚠️ 已释放部分空间，当前可用: ${storageInfo.value.availableMB}MB，建议选择轻量级模型`);
      }

    } catch (error) {
      loadingInstance.close();
      throw error;
    }

  } catch (error) {
    console.error('释放存储空间失败:', error);
    ElMessage.error('释放存储空间失败: ' + error.message);
  } finally {
    fixingStorage.value = false;
  }
};

// 显示轻量模型推荐
const showLightModelRecommendation = async () => {
  try {
    const { getRecommendedLightModels } = await import('@/services/webllmService');
    const lightModels = getRecommendedLightModels();

    let message = '🎯 推荐轻量级模型（适合当前存储空间）:\n\n';

    lightModels.forEach((model, index) => {
      message += `${index + 1}. ${model.key.toUpperCase()}\n`;
      message += `   大小: ${model.size}\n`;
      message += `   描述: ${model.description}\n\n`;
    });

    message += '💡 这些模型虽然体积小，但对于宠物数据分析完全够用！';

    const result = await ElMessageBox.confirm(
      message,
      '轻量级模型推荐',
      {
        confirmButtonText: '选择第一个推荐模型',
        cancelButtonText: '我知道了',
        type: 'info'
      }
    );

    // 如果用户选择应用推荐模型
    if (result === 'confirm' && lightModels.length > 0) {
      settings.aiConfig.webllm.model = lightModels[0].key;
      await saveSettings();
      ElMessage.success(`已切换到推荐模型: ${lightModels[0].key.toUpperCase()}`);
    }

  } catch (error) {
    if (error !== 'cancel') {
      console.error('显示模型推荐失败:', error);
      ElMessage.error('显示模型推荐失败: ' + error.message);
    }
  }
};

// 增强的存储信息检查（基于storage-explorer.html）
const refreshStorageInfo = async () => {
  refreshingStorage.value = true;
  try {
    // 1. 基础存储信息
    const estimate = await navigator.storage.estimate();
    const usedMB = Math.round((estimate.usage || 0) / 1024 / 1024);
    const quotaMB = Math.round((estimate.quota || 0) / 1024 / 1024);
    const availableMB = quotaMB - usedMB;
    const usagePercent = Math.round((usedMB / quotaMB) * 100);

    // 2. 分析IndexedDB数据库
    let indexedDBDatabases = [];
    let webllmDatabaseCount = 0;
    try {
      const databases = await indexedDB.databases();
      for (const db of databases) {
        const isWebLLM = db.name && (
          db.name.includes('webllm') ||
          db.name.includes('mlc') ||
          db.name.includes('tvmjs')
        );

        indexedDBDatabases.push({
          name: db.name,
          version: db.version || 'unknown',
          isWebLLM
        });

        if (isWebLLM) {
          webllmDatabaseCount++;
        }
      }
    } catch (err) {
      console.warn('无法获取IndexedDB信息:', err);
    }

    // 3. 分析Cache Storage
    let cacheStorages = [];
    let webllmCacheCount = 0;
    try {
      const cacheNames = await caches.keys();
      for (const cacheName of cacheNames) {
        const isWebLLM = cacheName.includes('webllm') ||
                        cacheName.includes('mlc') ||
                        cacheName.includes('tvmjs');

        cacheStorages.push({
          name: cacheName,
          isWebLLM
        });

        if (isWebLLM) {
          webllmCacheCount++;
        }
      }
    } catch (err) {
      console.warn('无法获取Cache Storage信息:', err);
    }

    // 更新存储信息
    storageInfo.value = {
      usedMB,
      totalMB: quotaMB,
      availableMB,
      usagePercent,
      webllmUsedMB: 0, // 保持兼容性
      webllmModels: [], // 保持兼容性
      webllmDatabases: indexedDBDatabases.filter(db => db.isWebLLM),
      webllmCaches: cacheStorages.filter(cache => cache.isWebLLM),
      indexedDBDatabases,
      cacheStorages,
      webllmDatabaseCount,
      webllmCacheCount
    };

    console.log('存储信息更新:', {
      总存储: `${usedMB}MB / ${quotaMB}MB`,
      WebLLM数据库: webllmDatabaseCount,
      WebLLM缓存: webllmCacheCount,
      总数据库: indexedDBDatabases.length,
      总缓存: cacheStorages.length
    });

  } catch (error) {
    console.error('获取存储信息失败:', error);
    ElMessage.error('获取存储信息失败: ' + error.message);
  } finally {
    refreshingStorage.value = false;
  }
};

const modelStatus = ref('not_downloaded'); // 'not_downloaded' | 'downloading' | 'ready' | 'error'

// 计算已缓存的模型数量
const cachedModelsCount = computed(() => {
  return storageInfo.value.webllmModels?.filter(model => model.cached).length || 0;
});

const userEmail = computed(() => user.value?.email || '未登录');

// 计算当前DeepSeek模型是否支持思考功能
const isDeepSeekThinkingSupported = computed(() => {
  const currentModel = settings.aiConfig?.cloud?.deepseek?.model;
  return currentModel === 'deepseek-reasoner';
});

// 计算思考过程开关是否应该禁用（只有在非DeepSeek提供商时才禁用）
const isThinkingSwitchDisabled = computed(() => {
  return settings.aiConfig.cloud.provider !== 'deepseek';
});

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

// 获取下载按钮文本 - 显示详细进度
const getDownloadButtonText = () => {
  if (modelDownloading.value) {
    const statusText = downloadStatusText.value;

    if (statusText) {
      // 状态文本已经包含了进度信息，直接显示
      return statusText;
    } else {
      // 如果没有状态文本，显示基本的下载状态
      const progress = Math.round((downloadProgress.value || 0) * 100) / 100;
      if (progress > 0) {
        return `下载中... ${progress}%`;
      }
      return '下载中...';
    }
  }

  switch (modelStatus.value) {
    case 'error': return '重新下载';
    default: return '下载模型';
  }
};

// 获取测试按钮文本
const getTestButtonText = () => {
  if (testingWebLLMConnection.value) {
    return webllmTestStatus.value || '测试中...';
  }
  return '测试连接';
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
      model: settings.aiConfig.webllm.model,
      skipStorageCheck: skipStorageCheck.value
    });

    modelStatus.value = 'ready';
    downloadProgress.value = 100;
    downloadStatusText.value = '模型下载完成';

    // 将模型标记为已下载
    downloadedModels.value.add(settings.aiConfig.webllm.model);
    // 保存到localStorage
    const downloadedModelsArray = Array.from(downloadedModels.value);
    localStorage.setItem('webllm_downloaded_models', JSON.stringify(downloadedModelsArray));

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

    // 如果模型已准备好，将其添加到已下载列表
    if (isReady) {
      downloadedModels.value.add(currentModel);
      // 保存到localStorage
      const downloadedModelsArray = Array.from(downloadedModels.value);
      localStorage.setItem('webllm_downloaded_models', JSON.stringify(downloadedModelsArray));
    }

    // 模型状态检查完成
  } catch (error) {
    console.error('检查模型状态失败:', error);
    modelStatus.value = 'not_downloaded';
  }
};

// WebLLM连接测试
const testWebLLMConnection = async () => {
  if (testingWebLLMConnection.value) return;

  testingWebLLMConnection.value = true;
  webllmTestStatus.value = '初始化测试...';

  try {
    // 步骤1: 导入WebLLM服务
    webllmTestStatus.value = '导入WebLLM服务...';
    const { WebLLMService } = await import('@/services/webllmService');

    // 步骤2: 检查设备兼容性
    webllmTestStatus.value = '检查设备兼容性...';
    const compatibility = await WebLLMService.checkDeviceCompatibility();
    if (!compatibility.compatible) {
      throw new Error(`设备不兼容: ${compatibility.webgpuReason}`);
    }

    // 步骤3: 创建WebLLM服务实例
    webllmTestStatus.value = '创建服务实例...';
    const webllmService = new WebLLMService();

    // 步骤4: 初始化服务和加载模型
    webllmTestStatus.value = 'WebLLM引擎创建和模型加载...';
    await webllmService.initialize({
      model: settings.aiConfig.webllm.model
    });

    // 步骤5: 发送测试消息
    webllmTestStatus.value = '发送测试消息...';
    const response = await webllmService.chatCompletion([
      { role: 'user', content: '你好，请回复"测试成功"' }
    ], {
      temperature: 0.1,
      max_tokens: 20
    });

    // 步骤6: 验证响应
    webllmTestStatus.value = '验证响应...';
    if (response && response.choices && response.choices[0]?.message?.content) {
      webllmTestStatus.value = '测试成功！';
      ElMessage.success('WebLLM连接测试成功！模型响应正常');
      console.log('WebLLM测试响应:', response.choices[0].message.content);
    } else {
      throw new Error('模型无响应或响应格式错误');
    }

  } catch (error) {
    console.error('WebLLM连接测试失败:', error);
    webllmTestStatus.value = '测试失败';
    ElMessage.error(`WebLLM连接测试失败: ${error.message}`);
  } finally {
    // 延迟重置状态，让用户看到最终状态
    setTimeout(() => {
      testingWebLLMConnection.value = false;
      webllmTestStatus.value = '';
    }, 2000);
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

// 清除当前服务商的缓存
const clearCurrentProviderCache = async (provider) => {
  try {
    await ElMessageBox.confirm(
      `确定要清除 ${provider} 的API Key缓存吗？`,
      '确认清除缓存',
      {
        confirmButtonText: '确定',
        cancelButtonText: '取消',
        type: 'warning'
      }
    );

    removeApiKeyFromStorage(provider);
    refreshApiKeyStatus();
    ElMessage.success(`${provider} API Key缓存已清除`);
  } catch (error) {
    if (error !== 'cancel') {
      ElMessage.error(`清除缓存失败: ${error.message}`);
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

// 初始化DeepSeek思考过程状态
const initializeDeepSeekThinkingState = async () => {
  if (settings.aiConfig.cloud.provider === 'deepseek') {
    const currentModel = settings.aiConfig.cloud.deepseek.model;
    const currentThinking = settings.aiConfig.cloud.deepseek.showThinking;

    if (currentModel === 'deepseek-reasoner') {
      // reasoner模型应该默认开启思考过程
      if (!currentThinking) {
        settings.aiConfig.cloud.deepseek.showThinking = true;
        await saveSettings();
      }
    } else {
      // 其他模型应该默认关闭思考过程
      if (currentThinking) {
        settings.aiConfig.cloud.deepseek.showThinking = false;
        await saveSettings();
      }
    }
  }
};

// 处理思考过程开关变化
const handleThinkingSwitchChange = async (value) => {
  // 如果是关闭思考过程，直接保存
  if (!value) {
    await saveSettings();
    return;
  }

  // 如果是开启思考过程，检查当前模型是否支持
  if (!isDeepSeekThinkingSupported.value) {
    // 当前模型不支持，自动切换到reasoner模型
    try {
      await ElMessageBox.confirm(
        '思考过程功能需要使用DeepSeek-Reasoner模型。确认开启后将自动切换模型。',
        '开启思考过程',
        {
          confirmButtonText: '确认开启',
          cancelButtonText: '取消',
          type: 'info',
          center: true
        }
      );

      // 用户确认，切换模型并开启思考过程
      settings.aiConfig.cloud.deepseek.model = 'deepseek-reasoner';
      settings.aiConfig.cloud.deepseek.showThinking = true;
      await saveSettings();

      ElMessage.success('已切换到DeepSeek-Reasoner模型并启用思考过程');
    } catch (error) {
      // 用户取消，恢复开关状态
      settings.aiConfig.cloud.deepseek.showThinking = false;
    }
  } else {
    // 当前模型支持思考过程，直接保存
    await saveSettings();
    ElMessage.success('思考过程显示已开启');
  }
};

// 测试AI配置
const testAiConfig = async () => {
  testingAiConfig.value = true;

  try {
    // 导入测试日志工具
    const { createTestLogger } = await import('@/utils/testLogger');
    const logger = createTestLogger('AI配置测试');

    logger.start('开始测试AI配置');

    // 动态导入混合AI服务
    const { hybridAIService } = await import('@/services/hybridAiService');

    logger.step('正在测试API连接');

    // 测试当前配置
    const result = await hybridAIService.testCurrentConfig();

    if (result.success) {
      logger.success('API测试成功', {
        provider: result.provider.provider,
        service: result.provider.service
      });
      ElMessage.success(`✅ 配置测试成功！使用${result.provider.service} (${result.provider.provider})`);
    } else {
      logger.error('API测试失败', result.error);
      ElMessage.error(`❌ 配置测试失败: ${result.error}`);
    }
  } catch (error) {
    const { createTestLogger } = await import('@/utils/testLogger');
    const logger = createTestLogger('AI配置测试');
    logger.error('测试AI配置失败', error);
    ElMessage.error(`❌ 测试失败: ${error.message}`);
  } finally {
    testingAiConfig.value = false;
    const { createTestLogger } = await import('@/utils/testLogger');
    const logger = createTestLogger('AI配置测试');
    logger.finish();
  }
};

// 监听模型选择变化
watch(() => settings.aiConfig.webllm.model, async (newModel) => {
  if (settings.aiConfig.mode === 'webllm' && newModel) {
    console.log('模型选择变化:', newModel);
    await checkModelStatus();
  }
});

// 监听DeepSeek模型变化，自动调整思考过程开关
watch(() => settings.aiConfig.cloud.deepseek.model, async (newModel) => {
  if (settings.aiConfig.cloud.provider === 'deepseek') {
    if (newModel === 'deepseek-reasoner') {
      // 切换到reasoner模型时，自动开启思考过程
      if (!settings.aiConfig.cloud.deepseek.showThinking) {
        settings.aiConfig.cloud.deepseek.showThinking = true;
        await saveSettings();
        ElMessage.success('已自动开启思考过程显示（DeepSeek-Reasoner模型默认支持）');
      }
    } else {
      // 切换到其他模型时，自动关闭思考过程
      if (settings.aiConfig.cloud.deepseek.showThinking) {
        settings.aiConfig.cloud.deepseek.showThinking = false;
        await saveSettings();
        ElMessage.info('已自动关闭思考过程显示（当前模型不支持）');
      }
    }
  }
});

// 监听AI模式变化
watch(() => settings.aiConfig.mode, async (newMode) => {
  if (newMode === 'webllm') {
    await checkModelStatus();
  }
});

// 组件挂载时加载设置
onMounted(() => {
  // 开始加载
  loading.value = true;
  settingsLoading.value = true;
  aiConfigLoading.value = true;

  // 使用 nextTick 确保组件完全挂载后再执行异步操作
  nextTick(async () => {
    try {
      // 加载基础设置
      await loadSettings();

      // 加载WebLLM相关的本地存储数据
      loadWebLLMLocalData();

      // 基础设置和首页设置加载完成
      settingsLoading.value = false;

      // 延迟加载非关键数据
      nextTick(async () => {
        try {
          // 强制重新加载API密钥
          await loadApiKeysFromStorage();

          // 加载API Key状态
          refreshApiKeyStatus();

          // 初始化DeepSeek思考过程状态
          await initializeDeepSeekThinkingState();

          // AI配置加载完成
          aiConfigLoading.value = false;
        } catch (error) {
          console.error('延迟数据加载失败:', error);
          aiConfigLoading.value = false;
        }
      });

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
  padding: 16px;
  border-bottom: 1px solid #f0f0f0;
  transition: all 0.3s ease;
  border-radius: 8px;
  margin: 0 -16px 8px -16px;
}

.setting-item:hover {
  background-color: var(--el-fill-color-extra-light);
  transform: translateY(-1px);
  box-shadow: 0 2px 12px rgba(0, 0, 0, 0.08);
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

/* 紧凑的存储管理样式 */
.compact-storage-info {
  display: flex;
  align-items: center;
  gap: 12px;
  min-width: 280px;
}

.storage-summary {
  flex: 1;
}

.storage-summary-content {
  display: flex;
  align-items: center;
  gap: 8px;
  padding: 6px 10px;
  background: var(--el-fill-color-lighter);
  border-radius: 4px;
  cursor: pointer;
  transition: background-color 0.2s;
}

.storage-summary-content:hover {
  background: var(--el-fill-color-light);
}

.summary-text {
  font-size: 12px;
  color: var(--el-text-color-primary);
  font-weight: 500;
}

.summary-divider {
  color: var(--el-text-color-placeholder);
  font-size: 12px;
}

.info-icon {
  font-size: 14px;
  color: var(--el-color-info);
}

.compact-storage-actions {
  display: flex;
  gap: 8px;
  flex-shrink: 0;
  flex-wrap: wrap;
}

.compact-storage-actions .el-button {
  min-width: 60px;
  padding: 4px 12px;
}

/* 弹出框样式 */
.storage-detail-popover {
  padding: 0;
}

.detail-section {
  margin-bottom: 16px;
}

.detail-section:last-child {
  margin-bottom: 0;
}

.detail-section h4 {
  margin: 0 0 8px 0;
  font-size: 14px;
  font-weight: 600;
  color: var(--el-text-color-primary);
  border-bottom: 1px solid var(--el-border-color-lighter);
  padding-bottom: 4px;
}

.detail-item {
  display: flex;
  justify-content: space-between;
  align-items: center;
  padding: 4px 0;
  font-size: 13px;
}

.detail-item span:first-child {
  color: var(--el-text-color-regular);
}

.detail-item span:last-child {
  color: var(--el-text-color-primary);
  font-weight: 500;
}

/* 分析和清理弹出框样式 */
.analysis-popover,
.clearing-popover {
  padding: 0;
}

.popover-header {
  padding: 12px 16px;
  border-bottom: 1px solid var(--el-border-color-lighter);
  background: var(--el-fill-color-lighter);
}

.popover-header h4 {
  margin: 0 0 4px 0;
  font-size: 14px;
  font-weight: 600;
  color: var(--el-text-color-primary);
}

.analysis-status,
.clearing-status-text {
  font-size: 12px;
  color: var(--el-text-color-regular);
}

.analysis-logs,
.clearing-logs-container {
  max-height: 200px;
  overflow-y: auto;
  padding: 8px 16px;
  font-family: 'Courier New', monospace;
  font-size: 11px;
  line-height: 1.4;
  background: var(--el-fill-color-darker);
}

.analysis-log-item,
.clearing-log-item {
  padding: 2px 0;
  color: var(--el-text-color-regular);
  word-break: break-all;
  border-bottom: 1px solid var(--el-border-color-extra-light);
}

.analysis-log-item:last-child,
.clearing-log-item:last-child {
  border-bottom: none;
}

.analysis-log-item:hover,
.clearing-log-item:hover {
  background: var(--el-fill-color-light);
  padding: 2px 4px;
  border-radius: 3px;
}

/* 保持原有存储管理样式兼容性 */
.storage-info {
  display: flex;
  flex-direction: column;
  gap: 12px;
}

/* 现代化按钮样式增强 */
.el-button {
  transition: all 0.3s cubic-bezier(0.4, 0, 0.2, 1);
}

.el-button:hover {
  transform: translateY(-1px);
  box-shadow: 0 4px 12px rgba(0, 0, 0, 0.15);
}

.el-button:active {
  transform: translateY(0);
}

.el-button.is-round {
  border-radius: 20px;
}

/* API密钥输入组样式优化 */
.api-key-input-group {
  display: flex;
  align-items: center;
  gap: 8px;
}

.api-key-input-group .el-input {
  transition: all 0.3s ease;
}

.api-key-input-group .el-input:focus-within {
  transform: scale(1.02);
  box-shadow: 0 0 0 2px rgba(64, 158, 255, 0.2);
}

/* 存储空间警告图标样式 */
.storage-warning-icon {
  animation: pulse 2s infinite;
}

@keyframes pulse {
  0% {
    opacity: 1;
  }
  50% {
    opacity: 0.6;
  }
  100% {
    opacity: 1;
  }
}

.storage-warning-content {
  padding: 4px 0;
}

.warning-title {
  display: flex;
  align-items: center;
  font-weight: 600;
  color: #E6A23C;
  margin-bottom: 8px;
}

.warning-description {
  color: #606266;
  line-height: 1.4;
  margin-bottom: 8px;
}

.warning-actions {
  border-top: 1px solid #EBEEF5;
  padding-top: 8px;
}

.storage-stats {
  display: flex;
  gap: 16px;
  flex-wrap: wrap;
}

.webllm-storage-stats {
  display: flex;
  gap: 16px;
  flex-wrap: wrap;
  margin-top: 8px;
  padding-top: 8px;
  border-top: 1px solid var(--el-border-color-lighter);
}

.storage-text {
  font-size: 12px;
  color: #666;
  background: #f5f7fa;
  padding: 4px 8px;
  border-radius: 4px;
}

.webllm-text {
  background: #e8f4fd;
  color: #409eff;
  border: 1px solid #b3d8ff;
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

.provider-indicators {
  display: flex;
  align-items: center;
  gap: 6px;
}

.thinking-indicator {
  color: #f39c12;
  font-size: 14px;
  animation: thinking-pulse 2s ease-in-out infinite;
}

@keyframes thinking-pulse {
  0%, 100% { opacity: 0.7; }
  50% { opacity: 1; }
}

.provider-status-dot {
  width: 8px;
  height: 8px;
  border-radius: 50%;
  background-color: #67c23a;
  flex-shrink: 0;
}

/* WebLLM模型选择样式 */
.model-option {
  display: flex;
  justify-content: space-between;
  align-items: center;
  width: 100%;
}

.model-name {
  flex: 1;
  font-size: 14px;
}

.model-info {
  display: flex;
  align-items: center;
  gap: 8px;
}

.model-size {
  font-size: 12px;
  color: #67c23a;
  font-weight: 500;
}

.model-status-dot {
  width: 8px;
  height: 8px;
  border-radius: 50%;
  background-color: #67c23a;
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

/* API测试项样式 */
.api-test-item {
  margin-top: 8px;
  padding: 8px 16px;
  background: var(--el-fill-color-lighter);
  border-radius: 6px;
  border-left: 3px solid var(--el-color-primary);
}

.test-description {
  font-size: 13px;
  color: var(--el-text-color-regular);
}

/* Prompt预览样式 */
.prompt-preview-actions {
  margin-top: 12px;
}

.prompt-preview-content {
  max-height: 600px;
  overflow-y: auto;
}

.prompt-section {
  margin-bottom: 24px;
}

.prompt-section-title {
  display: flex;
  align-items: center;
  gap: 8px;
  margin: 0 0 12px 0;
  font-size: 16px;
  font-weight: 600;
  color: var(--el-text-color-primary);
  border-bottom: 1px solid var(--el-border-color-lighter);
  padding-bottom: 8px;
}

.prompt-text {
  background: var(--el-fill-color-darker);
  border: 1px solid var(--el-border-color);
  border-radius: 6px;
  padding: 16px;
  font-family: 'Courier New', monospace;
  font-size: 13px;
  line-height: 1.6;
  color: var(--el-text-color-primary);
  white-space: pre-wrap;
  word-break: break-word;
  max-height: 200px;
  overflow-y: auto;
}

.prompt-stats {
  margin-top: 16px;
  padding-top: 16px;
  border-top: 1px solid var(--el-border-color-lighter);
}

.auto-prompt-info {
  display: flex;
  flex-direction: column;
  gap: 8px;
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