<template>
  <div class="cloud-pan-test">
    <!-- 页面标题 -->
    <div class="page-header">
      <h1>☁️ 云存储服务测试</h1>
      <p>测试多种云存储服务的API功能</p>
    </div>

    <!-- 存储服务选择选项卡 -->
    <el-tabs v-model="activeTab" class="storage-tabs" @tab-change="handleTabChange">
      <el-tab-pane label="123云盘" name="123pan">
        <template #label>
          <span><i class="el-icon-folder"></i> 123云盘</span>
        </template>
      </el-tab-pane>
      <el-tab-pane label="滨纷云S3" name="binfen">
        <template #label>
          <span><i class="el-icon-cloudy"></i> 滨纷云S3</span>
        </template>
      </el-tab-pane>
    </el-tabs>

    <!-- 123云盘测试内容 -->
    <div v-show="activeTab === '123pan'" class="tab-content">
      <!-- 配置状态显示 -->
      <el-card class="config-card" shadow="hover">
      <template #header>
        <div class="card-header">
          <span>🔧 123云盘配置状态</span>
          <div class="header-actions">
            <el-button type="primary" @click="testConnection" :loading="testing">
              {{ testing ? '测试中...' : '测试连接' }}
            </el-button>
          </div>
        </div>
      </template>

      <div class="config-display">
        <el-row :gutter="20">
          <el-col :span="12">
            <div class="config-item">
              <label>Client ID:</label>
              <span>{{ config.clientId ? '已配置' : '未配置' }}</span>
            </div>
          </el-col>
          <el-col :span="12">
            <div class="config-item">
              <label>Client Secret:</label>
              <span>{{ config.clientSecret ? '已配置' : '未配置' }}</span>
            </div>
          </el-col>
        </el-row>
        <el-row :gutter="20">
          <el-col :span="12">
            <div class="config-item">
              <label>Base URL:</label>
              <span>{{ config.baseUrl || '未配置' }}</span>
            </div>
          </el-col>
          <el-col :span="12">
            <div class="config-item">
              <label>Base Path:</label>
              <span>{{ config.basePath || '未配置' }}</span>
              <el-button
                v-if="config.basePath"
                size="small"
                @click="previewBasePath"
                :loading="previewLoading"
                style="margin-left: 8px;"
              >
                预览
              </el-button>
            </div>
          </el-col>
        </el-row>

        <el-alert
          type="info"
          title="配置说明"
          description="请在设置页面中配置123云盘的API信息，配置完成后回到此页面进行测试。"
          :closable="false"
          show-icon
        />
      </div>

      <!-- 连接状态显示 -->
      <div v-if="connectionResult" class="connection-result">
        <el-alert
          :title="connectionResult.success ? '连接成功' : '连接失败'"
          :type="connectionResult.success ? 'success' : 'error'"
          :description="connectionResult.message"
          show-icon
          :closable="false"
        />
      </div>
    </el-card>

    <!-- 功能测试区域 -->
    <div class="test-sections">





      <!-- 文件管理 -->
      <el-card class="test-card" shadow="hover">
        <template #header>
          <div class="card-header">
            <span>📋 文件管理</span>
            <div class="header-buttons">
              <el-button type="success" @click="initializePetStorage" :loading="creating">
                初始化宠物文件夹
              </el-button>
              <el-button type="primary" @click="loadFileList" :loading="loading">
                刷新列表
              </el-button>
            </div>
          </div>
        </template>

        <div class="test-section">
          <!-- 隐藏的文件上传组件 -->
          <el-upload
            ref="folderUploadRef"
            :auto-upload="false"
            :on-change="handleFolderFileSelect"
            :show-file-list="false"
            style="display: none;"
            multiple
          >
          </el-upload>

          <!-- 导航区域 -->
          <div class="navigation-area" style="margin-top: 20px; margin-bottom: 16px; display: flex; align-items: center; gap: 12px;">
            <el-button 
              type="primary" 
              :icon="ArrowLeft" 
              @click="goBack" 
              :disabled="navigationHistory.length <= 1"
              size="small"
            >
              后退
            </el-button>
            <el-button 
              type="primary" 
              :icon="ArrowRight" 
              @click="goForward" 
              :disabled="forwardHistory.length === 0"
              size="small"
            >
              前进
            </el-button>
            <el-button 
              type="info" 
              :icon="HomeFilled" 
              @click="goToRoot" 
              size="small"
            >
              根目录
            </el-button>
            <el-breadcrumb separator="/" style="margin-left: 12px;">
              <el-breadcrumb-item v-for="(item, index) in breadcrumbItems" :key="index">
                <span 
                  :style="{ cursor: index < breadcrumbItems.length - 1 ? 'pointer' : 'default' }"
                  @click="index < breadcrumbItems.length - 1 && navigateToBreadcrumb(index)"
                >
                  {{ item.name }}
                </span>
              </el-breadcrumb-item>
            </el-breadcrumb>
          </div>

          <!-- 文件列表表格 -->
          <el-table :data="fileList" style="width: 100%;" v-loading="loading">
            <el-table-column prop="filename" label="文件名" min-width="200">
              <template #default="scope">
                <span
                  :style="{ cursor: scope.row.type === 1 ? 'pointer' : 'default', color: scope.row.type === 1 ? '#409EFF' : 'inherit' }"
                  @dblclick="scope.row.type === 1 && enterFolder(scope.row)"
                >
                  {{ scope.row.filename }}
                </span>
              </template>
            </el-table-column>
            <el-table-column prop="type" label="类型" width="80">
              <template #default="scope">
                {{ scope.row.type === 1 ? '📁' : '📄' }}
              </template>
            </el-table-column>
            <el-table-column prop="id" label="文件夹ID" width="120">
              <template #default="scope">
                <span v-if="scope.row.type === 1">{{ scope.row.id }}</span>
                <span v-else style="color: #c0c4cc;">-</span>
              </template>
            </el-table-column>
            <el-table-column label="文件夹类型" width="120">
              <template #default="scope">
                <el-tag v-if="scope.row.type === 1 && scope.row.folderType" size="small" :type="getFolderTypeTagType(scope.row.folderType)">
                  {{ getFolderTypeDisplayName(scope.row.folderType) }}
                </el-tag>
                <span v-else-if="scope.row.type === 1" style="color: #c0c4cc;">未知</span>
                <span v-else style="color: #c0c4cc;">-</span>
              </template>
            </el-table-column>
            <el-table-column prop="size" label="大小" width="100">
              <template #default="scope">
                {{ scope.row.type === 0 ? formatFileSize(scope.row.size) : '-' }}
              </template>
            </el-table-column>
            <el-table-column prop="createTime" label="创建时间" width="180" />
            <el-table-column label="直链/预览" width="200">
              <template #default="scope">
                <div v-if="scope.row.type === 0">
                  <!-- 未获取直链时显示获取按钮 -->
                  <el-button 
                    v-if="!scope.row.directLink" 
                    size="small" 
                    type="primary" 
                    @click="getDirectLinkWithImageBed(scope.row)"
                    :loading="scope.row.gettingDirectLink"
                  >
                    {{ isImageFileByName(scope.row.filename) ? '获取图床链接' : '获取直链' }}
                  </el-button>
                  
                  <!-- 已获取直链时的显示 -->
                  <div v-else>
                    <!-- 图片文件显示预览 -->
                    <div v-if="isImageFileByName(scope.row.filename)" class="image-preview-container">
                      <el-image
                        :src="scope.row.directLink"
                        :preview-src-list="[scope.row.directLink]"
                        fit="cover"
                        style="width: 60px; height: 40px; border-radius: 4px; cursor: pointer;"
                        :preview-teleported="true"
                      >
                        <template #error>
                          <div class="image-error">
                            <el-icon><Picture /></el-icon>
                          </div>
                        </template>
                      </el-image>
                      <div style="margin-top: 4px;">
                        <el-link 
                          :href="scope.row.directLink" 
                          target="_blank" 
                          type="primary"
                          style="font-size: 11px;"
                        >
                          查看原图
                        </el-link>
                      </div>
                    </div>
                    
                    <!-- 非图片文件显示链接 -->
                    <el-link 
                      v-else
                      :href="scope.row.directLink" 
                      target="_blank" 
                      type="primary"
                      style="font-size: 12px;"
                    >
                      打开链接
                    </el-link>
                  </div>
                </div>
                <span v-else style="color: #c0c4cc;">-</span>
              </template>
            </el-table-column>
            <el-table-column label="下载文件" width="150">
              <template #default="scope">
                <div v-if="scope.row.type === 0">
                  <el-button 
                    size="small" 
                    type="primary" 
                    @click="testDownloadApi(scope.row)"
                    :loading="scope.row.testingDownload"
                  >
                    {{ scope.row.testingDownload ? '下载中...' : '下载文件' }}
                  </el-button>
                  <div v-if="scope.row.downloadTestResult" style="margin-top: 4px;">
                    <el-tag 
                      :type="scope.row.downloadTestResult.success ? 'success' : 'danger'" 
                      size="small"
                    >
                      {{ scope.row.downloadTestResult.success ? '成功' : '失败' }}
                    </el-tag>
                    <div v-if="scope.row.downloadTestResult.isFree !== undefined" style="margin-top: 2px;">
                      <el-tag 
                      :type="scope.row.downloadTestResult.isFree ? 'success' : 'warning'" 
                      size="small"
                    >
                      {{ scope.row.downloadTestResult.isFree ? 
                           (scope.row.downloadTestResult.previewStarted ? '已预览' : 
                            scope.row.downloadTestResult.downloadStarted ? '已下载' : '免费') : '收费' }}
                    </el-tag>
                    </div>
                  </div>
                </div>
                <span v-else style="color: #c0c4cc;">-</span>
              </template>
            </el-table-column>
          </el-table>

          <!-- 新的上传控制区域 -->
          <div class="upload-control-area" style="margin-top: 20px; padding: 16px; background-color: #f8f9fa; border-radius: 8px;">
            <el-row :gutter="16" align="middle">
              <el-col :span="6">
                <el-upload
                  ref="newUploadRef"
                  :auto-upload="false"
                  :on-change="handleNewFileSelect"
                  :show-file-list="false"
                  multiple
                >
                  <el-button type="primary" :icon="UploadFilled">
                    选择文件
                  </el-button>
                </el-upload>
              </el-col>
              <el-col :span="12">
                <el-select
                  v-model="selectedFolderId"
                  placeholder="选择上传目标文件夹"
                  style="width: 100%"
                  :loading="loadingFolders"
                >
                  <el-option
                    v-for="folder in petFolders"
                    :key="folder.value"
                    :label="folder.label"
                    :value="folder.value"
                  >
                    <span>{{ folder.label }}</span>
                    <span style="float: right; color: #8492a6; font-size: 12px;">ID: {{ folder.value }}</span>
                  </el-option>
                </el-select>
              </el-col>
              <el-col :span="6">
                <el-button
                  type="success"
                  @click="startUpload"
                  :loading="uploading"
                  :disabled="!selectedFiles.length || !selectedFolderId"
                >
                  {{ uploading ? '上传中...' : '开始上传' }}
                </el-button>
              </el-col>
            </el-row>

            <!-- 选中文件显示 -->
            <div v-if="selectedFiles.length > 0" style="margin-top: 12px;">
              <el-tag
                v-for="(file, index) in selectedFiles"
                :key="index"
                closable
                @close="removeFile(index)"
                style="margin-right: 8px; margin-bottom: 4px;"
              >
                {{ file.name }}
              </el-tag>
            </div>

            <!-- 上传进度 -->
            <div v-if="uploadProgress > 0" style="margin-top: 12px;">
              <el-progress :percentage="uploadProgress" :status="uploadStatus" />
            </div>
          </div>
        </div>
      </el-card>


    </div>



    <!-- 存储迁移测试面板 -->
    <el-card class="migration-test-card" shadow="hover" style="margin-top: 20px;">
      <template #header>
        <div class="card-header">
          <span>🔄 存储迁移可行性测试</span>
          <el-button type="success" @click="initializeMigrationTest" :loading="migrationTest.initializing">
            {{ migrationTest.initializing ? '初始化中...' : '初始化测试' }}
          </el-button>
        </div>
      </template>

      <!-- 测试状态显示 -->
      <div class="migration-status" style="margin-bottom: 20px;">
        <el-alert
          title="测试目标：验证123云盘能否完全替代Supabase作为项目的文件存储后端"
          type="info"
          :closable="false"
          style="margin-bottom: 15px;"
        />

        <el-row :gutter="20">
          <el-col :span="8">
            <div class="status-item">
              <span class="status-label">连接状态:</span>
              <el-tag :type="migrationTest.status.connected ? 'success' : 'danger'">
                {{ migrationTest.status.connected ? '已连接' : '未连接' }}
              </el-tag>
            </div>
          </el-col>
          <el-col :span="8">
            <div class="status-item">
              <span class="status-label">宠物数据:</span>
              <el-tag :type="migrationTest.status.petsLoaded ? 'success' : 'warning'">
                {{ migrationTest.status.petsLoaded ? `${pets.length}个宠物` : '未加载' }}
              </el-tag>
            </div>
          </el-col>
          <el-col :span="8">
            <div class="status-item">
              <span class="status-label">测试进度:</span>
              <el-tag :type="getMigrationProgressType()">
                {{ getMigrationProgressText() }}
              </el-tag>
            </div>
          </el-col>
        </el-row>
      </div>

      <!-- CRUD测试区域 -->
      <div class="crud-tests" v-if="migrationTest.status.connected">
        <el-row :gutter="20">
          <!-- Create 测试 -->
          <el-col :span="12">
            <el-card class="test-card create-card" shadow="hover">
              <template #header>
                <div class="test-header">
                  <span>📤 Create - 创建文件测试</span>
                  <el-tag :type="getTestStatusType('create')" size="small">
                    {{ getTestStatusText('create') }}
                  </el-tag>
                </div>
              </template>

              <div class="test-content">
                <el-form :model="migrationTest.create" label-width="80px" size="small">
                  <el-form-item label="宠物:">
                    <el-select v-model="migrationTest.create.selectedPet" placeholder="选择宠物" style="width: 100%">
                      <el-option
                        v-for="pet in pets"
                        :key="pet.id"
                        :label="pet.name"
                        :value="pet.id"
                      />
                    </el-select>
                  </el-form-item>
                  <el-form-item label="文件夹:">
                    <el-select v-model="migrationTest.create.folderType" placeholder="选择文件夹" style="width: 100%">
                      <el-option label="相册图片" value="photos" />
                      <el-option label="花费记录" value="expenses" />
                      <el-option label="健康记录" value="health" />
                      <el-option label="文档资料" value="documents" />
                      <el-option label="事件记录" value="events" />
                    </el-select>
                  </el-form-item>
                  <el-form-item label="上传API:">
                    <el-select v-model="migrationTest.create.uploadAPI" placeholder="选择上传API" style="width: 100%">
                      <el-option label="v1版本API" value="v1" />
                      <el-option label="v2版本API (备选v1)" value="v2" />
                      <el-option label="图片专用API (备选v1)" value="image" />
                    </el-select>
                  </el-form-item>
                  <el-form-item label="文件:">
                    <el-upload
                      ref="createTestUploadRef"
                      :auto-upload="false"
                      :on-change="handleCreateTestFileSelect"
                      :show-file-list="false"
                      accept="*/*"
                    >
                      <el-button size="small" type="primary">选择文件</el-button>
                    </el-upload>
                    <div v-if="migrationTest.create.selectedFile" class="selected-file">
                      {{ migrationTest.create.selectedFile.name }}
                    </div>
                  </el-form-item>
                </el-form>

                <el-button
                  type="success"
                  @click="testCreateOperation"
                  :loading="migrationTest.create.loading"
                  :disabled="!canTestCreate()"
                  style="width: 100%; margin-bottom: 10px;"
                >
                  {{ migrationTest.create.loading ? '测试中...' : '测试创建' }}
                </el-button>

                <div v-if="migrationTest.create.result" class="test-result">
                  <el-tag :type="migrationTest.create.result.success ? 'success' : 'danger'" size="small">
                    {{ migrationTest.create.result.success ? '✅ 成功' : '❌ 失败' }}
                  </el-tag>
                  <span class="result-time">{{ migrationTest.create.result.timestamp }}</span>
                  <div class="result-details">
                    <el-collapse>
                      <el-collapse-item title="查看详情" name="1">
                        <pre>{{ JSON.stringify(migrationTest.create.result.data, null, 2) }}</pre>
                      </el-collapse-item>
                    </el-collapse>
                  </div>
                </div>
              </div>
            </el-card>
          </el-col>

          <!-- Read 测试 -->
          <el-col :span="12">
            <el-card class="test-card read-card" shadow="hover">
              <template #header>
                <div class="test-header">
                  <span>📥 Read - 读取文件测试</span>
                  <el-tag :type="getTestStatusType('read')" size="small">
                    {{ getTestStatusText('read') }}
                  </el-tag>
                </div>
              </template>

              <div class="test-content">
                <el-form :model="migrationTest.read" label-width="80px" size="small">
                  <el-form-item label="文件夹ID:">
                    <el-input
                      v-model="migrationTest.read.folderId"
                      placeholder="输入要读取的文件夹ID"
                      style="width: 100%"
                    />
                  </el-form-item>
                  <el-form-item label="读取类型:">
                    <el-select v-model="migrationTest.read.readType" placeholder="选择读取类型" style="width: 100%">
                      <el-option label="文件列表" value="list" />
                      <el-option label="文件详情" value="detail" />
                      <el-option label="搜索文件" value="search" />
                      <el-option label="文件夹统计" value="stats" />
                    </el-select>
                  </el-form-item>
                  <el-form-item v-if="migrationTest.read.readType === 'detail'" label="文件ID:">
                    <el-input
                      v-model="migrationTest.read.fileId"
                      placeholder="输入要获取详情的文件ID"
                      style="width: 100%"
                    />
                  </el-form-item>
                  <el-form-item v-if="migrationTest.read.readType === 'search'" label="搜索关键词:">
                    <el-input
                      v-model="migrationTest.read.searchKeyword"
                      placeholder="输入搜索关键词"
                      style="width: 100%"
                    />
                  </el-form-item>
                  <el-form-item label="排序方式:">
                    <el-select v-model="migrationTest.read.orderBy" placeholder="选择排序字段" style="width: 100%">
                      <el-option label="文件名" value="fileName" />
                      <el-option label="文件大小" value="fileSize" />
                      <el-option label="创建时间" value="createTime" />
                      <el-option label="修改时间" value="updateTime" />
                    </el-select>
                  </el-form-item>
                  <el-form-item label="排序方向:">
                    <el-select v-model="migrationTest.read.orderDirection" placeholder="选择排序方向" style="width: 100%">
                      <el-option label="升序" value="asc" />
                      <el-option label="降序" value="desc" />
                    </el-select>
                  </el-form-item>
                  <el-form-item label="每页数量:">
                    <el-input-number
                      v-model="migrationTest.read.limit"
                      :min="1"
                      :max="1000"
                      style="width: 100%"
                    />
                  </el-form-item>
                </el-form>

                <el-button
                  type="primary"
                  @click="testReadOperation"
                  :loading="migrationTest.read.loading"
                  :disabled="!canTestRead()"
                  style="width: 100%; margin-bottom: 10px;"
                >
                  {{ migrationTest.read.loading ? '测试中...' : '测试读取' }}
                </el-button>

                <div v-if="migrationTest.read.result" class="test-result">
                  <el-tag :type="migrationTest.read.result.success ? 'success' : 'danger'" size="small">
                    {{ migrationTest.read.result.success ? '✅ 成功' : '❌ 失败' }}
                  </el-tag>
                  <span class="result-time">{{ migrationTest.read.result.timestamp }}</span>
                  <span class="result-type">类型: {{ migrationTest.read.result.readType }}</span>
                  
                  <!-- 文件列表展示 -->
                  <div v-if="migrationTest.read.result.success && migrationTest.read.result.data.fileList" class="file-list-display">
                    <h4>文件列表 ({{ migrationTest.read.result.data.fileList.length }} 个文件)</h4>
                    <el-table :data="migrationTest.read.result.data.fileList" size="small" max-height="300">
                      <el-table-column prop="name" label="文件名" width="200" />
                      <el-table-column prop="size" label="大小" width="100">
                        <template #default="scope">
                          {{ scope.row.isFolder ? '-' : formatFileSize(scope.row.size) }}
                        </template>
                      </el-table-column>
                      <el-table-column prop="type" label="类型" width="80">
                        <template #default="scope">
                          <el-tag :type="scope.row.isFolder ? 'primary' : 'success'" size="small">
                            {{ scope.row.isFolder ? '文件夹' : '文件' }}
                          </el-tag>
                        </template>
                      </el-table-column>
                      <el-table-column prop="extension" label="扩展名" width="80" />
                      <el-table-column prop="updateTime" label="修改时间" width="150" />
                      <el-table-column prop="id" label="ID" width="100" />
                    </el-table>
                  </div>

                  <!-- 文件详情展示 -->
                  <div v-if="migrationTest.read.result.success && migrationTest.read.result.data.id" class="file-detail-display">
                    <h4>文件详情</h4>
                    <el-descriptions :column="2" border size="small">
                      <el-descriptions-item label="文件名">{{ migrationTest.read.result.data.name }}</el-descriptions-item>
                      <el-descriptions-item label="文件ID">{{ migrationTest.read.result.data.id }}</el-descriptions-item>
                      <el-descriptions-item label="文件大小">{{ formatFileSize(migrationTest.read.result.data.size) }}</el-descriptions-item>
                      <el-descriptions-item label="文件类型">
                        <el-tag :type="migrationTest.read.result.data.isFolder ? 'primary' : 'success'" size="small">
                          {{ migrationTest.read.result.data.isFolder ? '文件夹' : '文件' }}
                        </el-tag>
                      </el-descriptions-item>
                      <el-descriptions-item label="扩展名">{{ migrationTest.read.result.data.extension || '-' }}</el-descriptions-item>
                      <el-descriptions-item label="MIME类型">{{ migrationTest.read.result.data.mimeType || '-' }}</el-descriptions-item>
                      <el-descriptions-item label="创建时间">{{ migrationTest.read.result.data.createTime || '-' }}</el-descriptions-item>
                      <el-descriptions-item label="修改时间">{{ migrationTest.read.result.data.updateTime || '-' }}</el-descriptions-item>
                      <el-descriptions-item label="访问时间">{{ migrationTest.read.result.data.accessTime || '-' }}</el-descriptions-item>
                      <el-descriptions-item label="下载链接">
                        <el-link v-if="migrationTest.read.result.data.downloadUrl" :href="migrationTest.read.result.data.downloadUrl" target="_blank" type="primary">
                          下载
                        </el-link>
                        <span v-else>-</span>
                      </el-descriptions-item>
                    </el-descriptions>
                  </div>

                  <!-- 文件夹统计展示 -->
                  <div v-if="migrationTest.read.result.success && migrationTest.read.result.data.totalFiles !== undefined" class="folder-stats-display">
                    <h4>文件夹统计</h4>
                    <el-row :gutter="20">
                      <el-col :span="6">
                        <el-statistic title="总文件数" :value="migrationTest.read.result.data.totalFiles" />
                      </el-col>
                      <el-col :span="6">
                        <el-statistic title="总文件夹数" :value="migrationTest.read.result.data.totalFolders" />
                      </el-col>
                      <el-col :span="6">
                        <el-statistic title="总大小" :value="formatFileSize(migrationTest.read.result.data.totalSize)" />
                      </el-col>
                      <el-col :span="6">
                        <el-statistic title="文件类型数" :value="Object.keys(migrationTest.read.result.data.fileTypes).length" />
                      </el-col>
                    </el-row>
                    
                    <!-- 文件类型分布 -->
                    <div v-if="Object.keys(migrationTest.read.result.data.fileTypes).length > 0" style="margin-top: 20px;">
                      <h5>文件类型分布</h5>
                      <el-tag v-for="(count, ext) in migrationTest.read.result.data.fileTypes" :key="ext" style="margin-right: 10px; margin-bottom: 5px;">
                        {{ ext }}: {{ count }}
                      </el-tag>
                    </div>
                  </div>

                  <div class="result-details">
                    <el-collapse>
                      <el-collapse-item title="查看原始数据" name="1">
                        <pre>{{ JSON.stringify(migrationTest.read.result.data, null, 2) }}</pre>
                      </el-collapse-item>
                    </el-collapse>
                  </div>
                </div>
              </div>
            </el-card>
          </el-col>
        </el-row>

        <el-row :gutter="20" style="margin-top: 20px;">
          <!-- Delete 测试 -->
          <el-col :span="24">
            <el-card class="test-card delete-card" shadow="hover">
              <template #header>
                <div class="test-header">
                  <span>🗑️ Delete - 删除文件测试</span>
                  <el-tag :type="getTestStatusType('delete')" size="small">
                    {{ getTestStatusText('delete') }}
                  </el-tag>
                </div>
              </template>

              <div class="test-content">
                <el-form :model="migrationTest.delete" label-width="80px" size="small">
                  <el-form-item label="文件ID:">
                    <el-input
                      v-model="migrationTest.delete.fileId"
                      placeholder="输入要删除的文件ID"
                      style="width: 100%"
                    />
                  </el-form-item>
                </el-form>

                <el-button
                  type="danger"
                  @click="testDeleteOperation"
                  :loading="migrationTest.delete.loading"
                  :disabled="!canTestDelete()"
                  style="width: 100%; margin-bottom: 10px;"
                >
                  {{ migrationTest.delete.loading ? '测试中...' : '测试删除' }}
                </el-button>

                <el-alert
                  title="⚠️ 警告：删除操作不可逆"
                  type="warning"
                  :closable="false"
                  style="margin-bottom: 10px;"
                />

                <div v-if="migrationTest.delete.result" class="test-result">
                  <el-tag :type="migrationTest.delete.result.success ? 'success' : 'danger'" size="small">
                    {{ migrationTest.delete.result.success ? '✅ 成功' : '❌ 失败' }}
                  </el-tag>
                  <span class="result-time">{{ migrationTest.delete.result.timestamp }}</span>
                  <div class="result-details">
                    <el-collapse>
                      <el-collapse-item title="查看详情" name="1">
                        <pre>{{ JSON.stringify(migrationTest.delete.result.data, null, 2) }}</pre>
                      </el-collapse-item>
                    </el-collapse>
                  </div>
                </div>
              </div>
            </el-card>
          </el-col>
        </el-row>
      </div>

      <!-- 测试总结 -->
      <div v-if="migrationTest.status.connected" class="test-summary" style="margin-top: 20px;">
        <el-card shadow="hover">
          <template #header>
            <span>📊 迁移可行性评估</span>
          </template>

          <div class="summary-content">
            <el-row :gutter="20">
              <el-col :span="6">
                <div class="summary-item">
                  <div class="summary-label">Create</div>
                  <el-tag :type="getTestStatusType('create')">
                    {{ getTestStatusText('create') }}
                  </el-tag>
                </div>
              </el-col>
              <el-col :span="6">
                <div class="summary-item">
                  <div class="summary-label">Read</div>
                  <el-tag :type="getTestStatusType('read')">
                    {{ getTestStatusText('read') }}
                  </el-tag>
                </div>
              </el-col>
              <el-col :span="6">
                <div class="summary-item">
                  <div class="summary-label">Delete</div>
                  <el-tag :type="getTestStatusType('delete')">
                    {{ getTestStatusText('delete') }}
                  </el-tag>
                </div>
              </el-col>
            </el-row>

            <div class="overall-assessment" style="margin-top: 20px;">
              <h3>🎯 整体评估</h3>
              <div class="assessment-result">
                <el-tag :type="getOverallAssessmentType()" size="large">
                  {{ getOverallAssessmentText() }}
                </el-tag>
              </div>
              <div class="recommendations" style="margin-top: 15px;">
                <h4>💡 建议:</h4>
                <ul>
                  <li v-for="recommendation in getMigrationRecommendations()" :key="recommendation">
                    {{ recommendation }}
                  </li>
                </ul>
              </div>
            </div>
          </div>
        </el-card>
      </div>
    </el-card>

    <!-- 云盘测试面板区域 -->
    <div class="test-panels-section">
      <el-card class="test-card" shadow="hover">
        <template #header>
          <span>🔧 云盘测试面板</span>
        </template>
        
        <!-- 整合后的测试面板区域 -->
        <div class="integrated-test-panels">
          <!-- 功能整合说明 -->
          <div class="integration-notice">
            <el-alert
              title="面板功能整合说明"
              type="info"
              :closable="false"
              show-icon
            >
              <template #default>
                <p><strong>已将原有8个独立面板整合为3个主要功能区域：</strong></p>
                <ul>
                  <li>🔧 <strong>核心功能测试</strong>：API测试 + 存储功能测试（选项卡形式）</li>
                  <li>📁 <strong>存储管理</strong>：结构化存储管理 + 存储目录统计（选项卡形式）</li>
                  <li>🛠️ <strong>维护工具</strong>：数据一致性检查 + 重复文件清理 + 文件名测试（选项卡形式）</li>
                </ul>
                <p><strong>已移除：</strong>文件上传测试面板、直链功能面板（功能已整合到其他面板中）</p>
              </template>
            </el-alert>
          </div>

          <!-- 核心功能测试 -->
          <div class="core-function-section">
            <div class="panel-item">
              <h3 class="section-title">🔧 核心功能测试</h3>
              <el-tabs type="border-card">
                <el-tab-pane label="🔌 API测试" name="api">
                  <ApiTestPage />
                </el-tab-pane>
                <el-tab-pane label="💾 存储测试" name="storage">
                  <StorageTestPanel />
                </el-tab-pane>
              </el-tabs>
            </div>
          </div>

          <!-- 存储管理 -->
          <div class="storage-management-section">
            <div class="panel-item">
              <h3 class="section-title">📁 存储管理</h3>
              <el-tabs type="border-card">
                <el-tab-pane label="🗂️ 结构化存储" name="structured">
                  <StructuredStoragePanel />
                </el-tab-pane>
                <el-tab-pane label="📊 目录统计" name="directory">
                  <StorageDirectoryManager />
                </el-tab-pane>
              </el-tabs>
            </div>
          </div>

          <!-- 维护工具 -->
          <div class="maintenance-tools-section">
            <div class="panel-item">
              <h3 class="section-title">🛠️ 维护工具</h3>
              <el-tabs type="border-card">
                <el-tab-pane label="🔍 数据一致性" name="consistency">
                  <DataConsistencyPanel />
                </el-tab-pane>
                <el-tab-pane label="🧹 重复清理" name="cleanup">
                  <DuplicateCleanupPanel />
                </el-tab-pane>
                <el-tab-pane label="📝 文件名测试" name="filename">
                  <FileNameTestPanel />
                </el-tab-pane>
                <el-tab-pane label="💰 花费图片迁移" name="expense-migration">
                  <ExpenseImageMigrationManager />
                </el-tab-pane>
              </el-tabs>
            </div>
          </div>
        </div>
      </el-card>
    </div>

    <!-- 操作结果显示 -->
    <el-card v-if="lastResult" class="result-card" shadow="hover">
      <template #header>
        <span>📊 操作结果</span>
      </template>
      <pre class="result-content">{{ JSON.stringify(lastResult, null, 2) }}</pre>
    </el-card>
    </div>

    <!-- 滨纷云S3测试内容 -->
    <div v-show="activeTab === 'binfen'" class="tab-content">
      <!-- 滨纷云配置状态显示 -->
      <el-card class="config-card" shadow="hover">
        <template #header>
          <div class="card-header">
            <span>🔧 滨纷云S3配置状态</span>
            <div class="header-actions">
              <el-button type="primary" @click="testBinfenConnection" :loading="binfenTesting">
                {{ binfenTesting ? '测试中...' : '测试连接' }}
              </el-button>
            </div>
          </div>
        </template>

        <div class="config-display">
          <el-row :gutter="20">
            <el-col :span="12">
              <div class="config-item">
                <label>Access Key ID:</label>
                <span>{{ binfenConfig.accessKeyId ? '已配置' : '未配置' }}</span>
              </div>
            </el-col>
            <el-col :span="12">
              <div class="config-item">
                <label>Secret Access Key:</label>
                <span>{{ binfenConfig.secretAccessKey ? '已配置' : '未配置' }}</span>
              </div>
            </el-col>
          </el-row>
          <el-row :gutter="20">
            <el-col :span="12">
              <div class="config-item">
                <label>Endpoint:</label>
                <span>{{ binfenConfig.endpoint || '未配置' }}</span>
              </div>
            </el-col>
            <el-col :span="12">
              <div class="config-item">
                <label>Bucket:</label>
                <span>{{ binfenConfig.bucket || '未配置' }}</span>
              </div>
            </el-col>
          </el-row>

          <el-alert
            type="info"
            title="配置说明"
            description="请在设置页面中配置滨纷云S3的API信息，配置完成后回到此页面进行测试。滨纷云兼容S3 API，支持标准的对象存储操作。"
            :closable="false"
            show-icon
          />
        </div>

        <!-- 连接状态显示 -->
        <div v-if="binfenConnectionResult" class="connection-result">
          <el-alert
            :title="binfenConnectionResult.success ? '连接成功' : '连接失败'"
            :type="binfenConnectionResult.success ? 'success' : 'error'"
            :description="binfenConnectionResult.message"
            show-icon
            :closable="false"
          />
        </div>
      </el-card>

      <!-- 滨纷云功能测试区域 -->
      <div class="test-sections">
        <!-- 存储桶管理 -->
        <el-card class="test-card" shadow="hover">
          <template #header>
            <div class="card-header">
              <span>🪣 存储桶管理</span>
              <div class="header-buttons">
                <el-button type="primary" @click="listBinfenBuckets" :loading="binfenLoading">
                  刷新存储桶列表
                </el-button>
              </div>
            </div>
          </template>

          <div class="test-section">
            <el-table :data="binfenBuckets" style="width: 100%;" v-loading="binfenLoading">
              <el-table-column prop="name" label="存储桶名称" min-width="200" />
              <el-table-column prop="creationDate" label="创建时间" width="180" />
              <el-table-column label="操作" width="200">
                <template #default="scope">
                  <el-button size="small" @click="selectBinfenBucket(scope.row.name)">
                    选择
                  </el-button>
                  <el-button size="small" type="info" @click="getBinfenBucketInfo(scope.row.name)">
                    详情
                  </el-button>
                </template>
              </el-table-column>
            </el-table>
          </div>
        </el-card>

        <!-- 对象管理 -->
        <el-card class="test-card" shadow="hover">
          <template #header>
            <div class="card-header">
              <span>📁 对象管理</span>
              <div class="header-buttons">
                <el-button type="success" @click="triggerBinfenUpload" :loading="binfenUploading">
                  上传文件
                </el-button>
                <el-button type="primary" @click="listBinfenObjects" :loading="binfenLoading">
                  刷新对象列表
                </el-button>
              </div>
            </div>
          </template>

          <div class="test-section">
            <!-- 隐藏的文件上传组件 -->
            <el-upload
              ref="binfenUploadRef"
              :auto-upload="false"
              :on-change="handleBinfenFileSelect"
              :show-file-list="false"
              style="display: none;"
              multiple
            >
            </el-upload>

            <!-- 当前路径显示 -->
            <div class="path-display" style="margin-bottom: 16px;">
              <el-input
                v-model="binfenCurrentPath"
                placeholder="当前路径 (例如: folder/subfolder/)"
                style="width: 300px; margin-right: 12px;"
              />
              <el-button @click="binfenCurrentPath = ''" size="small">根目录</el-button>
            </div>

            <!-- 对象列表 -->
            <el-table :data="binfenObjects" style="width: 100%;" v-loading="binfenLoading">
              <el-table-column prop="key" label="对象名称" min-width="300">
                <template #default="scope">
                  <span
                    :style="{ cursor: scope.row.isFolder ? 'pointer' : 'default', color: scope.row.isFolder ? '#409EFF' : 'inherit' }"
                    @dblclick="scope.row.isFolder && enterBinfenFolder(scope.row.key)"
                  >
                    {{ scope.row.isFolder ? '📁' : '📄' }} {{ scope.row.displayName }}
                  </span>
                </template>
              </el-table-column>
              <el-table-column prop="size" label="大小" width="120">
                <template #default="scope">
                  {{ scope.row.isFolder ? '-' : formatFileSize(scope.row.size) }}
                </template>
              </el-table-column>
              <el-table-column prop="lastModified" label="修改时间" width="180" />
              <el-table-column label="操作" width="280">
                <template #default="scope">
                  <el-button 
                    v-if="!scope.row.isFolder && isBinfenPreviewable(scope.row.displayName)" 
                    size="small" 
                    type="primary" 
                    @click="previewBinfenFile(scope.row.key)"
                    :icon="safeIsImageFile(scope.row.displayName) ? Picture : VideoPlay"
                  >
                    预览
                  </el-button>
                  <el-button v-if="!scope.row.isFolder" size="small" @click="downloadBinfenObject(scope.row.key)">
                    下载
                  </el-button>
                  <el-button size="small" type="danger" @click="deleteBinfenObject(scope.row.key)">
                    删除
                  </el-button>
                </template>
              </el-table-column>
            </el-table>
          </div>
        </el-card>

        <!-- 相册迁移管理 -->
        <el-card class="test-card" shadow="hover">
          <template #header>
            <div class="card-header">
              <span>📸 相册迁移管理</span>
              <el-tag type="info" size="small">缤纷云S3存储</el-tag>
            </div>
          </template>

          <div class="test-section">
            <el-alert
              title="相册迁移功能"
              type="info"
              description="将本地相册数据迁移到缤纷云S3存储，支持全量迁移、增量同步、数据备份和完整性验证。"
              :closable="false"
              show-icon
              style="margin-bottom: 16px;"
            />
            
            <!-- 相册迁移组件 -->
            <PhotoMigrationManager />
          </div>
        </el-card>

        <!-- 文档迁移管理 -->
        <el-card class="test-card" shadow="hover">
          <template #header>
            <div class="card-header">
              <span>📄 文档迁移管理</span>
              <el-tag type="success" size="small">Supabase存储桶</el-tag>
            </div>
          </template>

          <div class="test-section">
            <el-alert
              title="文档迁移功能"
              type="success"
              description="将AI分析报告等文档数据迁移到Supabase存储桶，支持阶段化迁移、数据备份、完整性验证和回滚功能。"
              :closable="false"
              show-icon
              style="margin-bottom: 16px;"
            />
            
            <!-- 文档迁移组件 -->
            <DocumentMigrationManager />
          </div>
        </el-card>

        <!-- 文档迁移管理2 -->
        <el-card class="test-card" shadow="hover">
          <template #header>
            <div class="card-header">
              <span>📄 文档迁移管理2</span>
              <el-tag type="success" size="small">参考照片迁移逻辑</el-tag>
            </div>
          </template>

          <div class="test-section">
            <el-alert
              title="新版文档迁移功能"
              type="success"
              description="参考照片迁移面板的逻辑重构，支持正确的用户文件夹结构和路径生成，确保文档迁移到正确的缤纷云S3存储位置。"
              :closable="false"
              show-icon
              style="margin-bottom: 16px;"
            />

            <!-- 文档迁移管理2组件 -->
            <DocumentMigrationManager2 />
          </div>
        </el-card>

        <!-- 花费记录图片迁移管理 -->
        <el-card class="test-card" shadow="hover">
          <template #header>
            <div class="card-header">
              <span>💰 花费记录图片迁移</span>
              <el-tag type="warning" size="small">缤纷云S3</el-tag>
            </div>
          </template>

          <div class="test-section">
            <el-alert
              title="花费记录图片迁移功能"
              type="warning"
              description="将花费记录中的图片从Supabase存储迁移到缤纷云S3，支持阶段化迁移、批量处理、完整性验证和错误恢复。"
              :closable="false"
              show-icon
              style="margin-bottom: 16px;"
            />

            <!-- 花费记录图片迁移组件 -->
            <ExpenseImageMigrationManager />
          </div>
        </el-card>

        <!-- 操作结果显示 -->
        <el-card v-if="binfenLastResult" class="result-card" shadow="hover">
          <template #header>
            <span>📊 操作结果</span>
          </template>
          <pre class="result-content">{{ JSON.stringify(binfenLastResult, null, 2) }}</pre>
        </el-card>
      </div>
    </div>
  </div>

  <!-- 滨纷云文件预览对话框 -->
  <el-dialog 
    v-model="binfenPreviewVisible" 
    :title="`预览文件: ${binfenPreviewFileName}`" 
    width="80%" 
    center
    :close-on-click-modal="false"
  >
    <div class="preview-container" v-loading="previewLoading">
      <!-- 图片预览 -->
      <div v-if="binfenPreviewFileType === 'image'" class="image-preview">
        <img 
          :src="binfenPreviewUrl" 
          :alt="binfenPreviewFileName" 
          style="max-width: 100%; max-height: 70vh; object-fit: contain;"
          @error="handlePreviewError"
        />
      </div>
      
      <!-- 视频预览 -->
      <div v-else-if="binfenPreviewFileType === 'video'" class="video-preview">
        <video 
          :src="binfenPreviewUrl" 
          controls 
          style="max-width: 100%; max-height: 70vh;"
          @error="handlePreviewError"
        >
          您的浏览器不支持视频播放。
        </video>
      </div>
      
      <!-- 预览失败提示 -->
      <div v-else class="preview-error">
        <el-empty description="无法预览此文件类型" />
      </div>
    </div>
    
    <template #footer>
      <el-button @click="binfenPreviewVisible = false">关闭</el-button>
      <el-button type="primary" @click="downloadBinfenObject(binfenPreviewFileName)">下载文件</el-button>
    </template>
  </el-dialog>
</template>

<script setup>
import { ref, reactive, onMounted, computed } from 'vue'
import { ElMessage, ElMessageBox } from 'element-plus'
import { UploadFilled, Folder, Document, ArrowLeft, ArrowRight, HomeFilled, Picture, VideoPlay } from '@element-plus/icons-vue'
import { CloudPan123Client } from '@/services/storage/CloudPan123Client.js'
import { PetFileManager } from '@/services/storage/PetFileManager.js'
import { globalSettings, saveSettings, loadSettings } from '@/utils/settings.js'
import { supabase } from '@/utils/supabase.js'
import { safeIsImageFile, safeIsVideoFile, isPreviewableFile } from '@/utils/file-name-debug.js'

// 导入测试面板组件
import StorageDirectoryManager from '@/components/settings/StorageDirectoryManager.vue'
import DataConsistencyPanel from '@/components/settings/DataConsistencyPanel.vue'
import DuplicateCleanupPanel from '@/components/settings/DuplicateCleanupPanel.vue'
import StorageTestPanel from '@/components/settings/StorageTestPanel.vue'
import ApiTestPage from '@/components/settings/ApiTestPage.vue'
import StructuredStoragePanel from '@/components/settings/StructuredStoragePanel.vue'
// FolderCreationTestPanel 已合并到 StructuredStoragePanel 中
import FileNameTestPanel from '@/components/settings/FileNameTestPanel.vue'
import PhotoMigrationManager from '@/components/migration/PhotoMigrationManager.vue'
import DocumentMigrationManager from '@/components/migration/DocumentMigrationManager.vue'
import DocumentMigrationManager2 from '@/components/migration/DocumentMigrationManager2.vue'
import ExpenseImageMigrationManager from '@/components/migration/ExpenseImageMigrationManager.vue'

// 选项卡切换
const activeTab = ref('123pan')

// 123云盘响应式数据
const config = reactive({
  clientId: '',
  clientSecret: '',
  baseUrl: 'https://open-api.123pan.com',
  basePath: ''
})

const testing = ref(false)
const connectionResult = ref(null)

// 滨纷云S3响应式数据
const binfenConfig = reactive({
  accessKeyId: '',
  secretAccessKey: '',
  endpoint: '',
  bucket: ''
})

const binfenTesting = ref(false)
const binfenConnectionResult = ref(null)
const binfenLoading = ref(false)
const binfenUploading = ref(false)
const binfenBuckets = ref([])
const binfenObjects = ref([])
const binfenCurrentPath = ref('')
const binfenLastResult = ref(null)
const binfenUploadRef = ref(null)

// 滨纷云预览相关
const binfenPreviewVisible = ref(false)
const binfenPreviewUrl = ref('')
const binfenPreviewFileType = ref('')
const binfenPreviewFileName = ref('')
const creating = ref(false)
const uploading = ref(false)
const loading = ref(false)
const previewLoading = ref(false)

const selectedFile = ref(null)
const uploadParentId = ref('')
const uploadProgress = ref(0)
const uploadStatus = ref('')
const listParentId = ref('')
const fileList = ref([])
const lastResult = ref(null)
const directLinkFolderId = ref('')
const directLinkLoading = ref(false)

// 导航相关
const navigationHistory = ref([{ id: 0, name: '根目录' }]) // 导航历史
const forwardHistory = ref([]) // 前进历史
const currentFolderId = ref(0) // 当前文件夹ID



// 宠物数据
const pets = ref([])
const petFolderStructure = [
  '相册图片',
  '花费记录',
  '健康记录',
  '文档资料',
  '事件记录'
]

// 文件夹上传相关
const folderUploadRef = ref(null)
const currentUploadFolder = ref(null)
const folderUploadFiles = ref([])

// 新的上传控制相关
const newUploadRef = ref(null)
const selectedFiles = ref([])
const selectedFolderId = ref('')
const petFolders = ref([])
const loadingFolders = ref(false)

// 宠物目录结构相关
const petDirectoryStructure = ref([])
const loadingStructure = ref(false)
const activeStructureNames = ref([])

// 存储迁移测试相关
const migrationTest = reactive({
  initializing: false,
  status: {
    connected: false,
    petsLoaded: false
  },
  create: {
    selectedPet: '',
    folderType: '',
    selectedFile: null,
    loading: false,
    result: null,
    uploadAPI: 'v1'
  },
  read: {
    folderId: '',
    readType: 'list',
    fileId: '',
    searchKeyword: '',
    orderBy: 'fileName',
    orderDirection: 'asc',
    limit: 100,
    loading: false,
    result: null
  },
  delete: {
    fileId: '',
    loading: false,
    result: null
  }
})

const createTestUploadRef = ref(null)
const updateTestUploadRef = ref(null)

let client = null
let petFileManager = null

// 初始化
onMounted(async () => {
  await loadSettings()
  loadConfig()

  // 获取宠物列表
  try {
    await fetchPets()
  } catch (error) {
    console.warn('初始化时获取宠物列表失败:', error)
  }
})

// 加载配置
const loadConfig = () => {
  console.log('开始加载配置...')
  console.log('globalSettings:', globalSettings)

  // 加载123云盘配置
  if (globalSettings.storage?.cloudPan123) {
    const settings = globalSettings.storage.cloudPan123
    console.log('找到123云盘配置:', settings)

    // 使用Object.assign更新reactive对象
    Object.assign(config, {
      clientId: settings.clientId || '',
      clientSecret: settings.clientSecret || '',
      baseUrl: settings.baseUrl || 'https://open-api.123pan.com',
      basePath: settings.basePath || ''
    })

    console.log('123云盘配置已更新:', config)
  } else {
    console.log('未找到123云盘配置')
  }

  // 加载滨纷云配置 - 优先从globalSettings读取，如果没有则从环境变量读取
  let binfenSettings = null
  
  if (globalSettings.storage?.binfenS3) {
    binfenSettings = globalSettings.storage.binfenS3
    console.log('从globalSettings找到滨纷云S3配置:', binfenSettings)
  } else {
    // 从环境变量读取配置
    console.log('从环境变量读取滨纷云S3配置...')
    binfenSettings = {
      accessKeyId: import.meta.env.VITE_BINFEN_S3_ACCESS_KEY_ID || '',
      secretAccessKey: import.meta.env.VITE_BINFEN_S3_SECRET_ACCESS_KEY || '',
      endpoint: import.meta.env.VITE_BINFEN_S3_ENDPOINT || '',
      bucket: import.meta.env.VITE_BINFEN_S3_BUCKET || ''
    }
    console.log('从环境变量读取的滨纷云S3配置:', {
      accessKeyId: binfenSettings.accessKeyId ? '***已设置***' : '未设置',
      secretAccessKey: binfenSettings.secretAccessKey ? '***已设置***' : '未设置',
      endpoint: binfenSettings.endpoint || '未设置',
      bucket: binfenSettings.bucket || '未设置'
    })
  }

  if (binfenSettings && (binfenSettings.accessKeyId || binfenSettings.secretAccessKey || binfenSettings.endpoint || binfenSettings.bucket)) {
    Object.assign(binfenConfig, {
      accessKeyId: binfenSettings.accessKeyId || '',
      secretAccessKey: binfenSettings.secretAccessKey || '',
      endpoint: binfenSettings.endpoint || '',
      bucket: binfenSettings.bucket || ''
    })

    console.log('滨纷云S3配置已更新:', {
      accessKeyId: binfenConfig.accessKeyId ? '***已设置***' : '未设置',
      secretAccessKey: binfenConfig.secretAccessKey ? '***已设置***' : '未设置',
      endpoint: binfenConfig.endpoint || '未设置',
      bucket: binfenConfig.bucket || '未设置'
    })
  } else {
    console.log('未找到滨纷云S3配置')
  }
}

// 选项卡切换处理
const handleTabChange = (tabName) => {
  console.log('切换到选项卡:', tabName)
  // 可以在这里添加切换选项卡时的逻辑
  if (tabName === 'binfen') {
    // 切换到滨纷云时重新加载配置
    loadConfig()
  }
}



// 测试连接
const testConnection = async () => {
  if (!config.clientId || !config.clientSecret) {
    ElMessage.error('请先配置Client ID和Client Secret')
    return
  }

  testing.value = true
  connectionResult.value = null

  try {
    client = new CloudPan123Client(config)
    const result = await client.testConnection()
    connectionResult.value = result
    lastResult.value = result

    if (result.success) {
      // 同时初始化宠物文件管理器
      petFileManager = new PetFileManager(config)

      // 获取宠物列表
      try {
        await fetchPets()
      } catch (error) {
        console.warn('获取宠物列表失败:', error)
      }

      ElMessage.success('连接测试成功！')
    } else {
      ElMessage.error(`连接测试失败：${result.error}`)
      petFileManager = null
    }
  } catch (error) {
    connectionResult.value = { success: false, message: error.message }
    lastResult.value = { error: error.message }
    ElMessage.error(`连接测试失败：${error.message}`)
    client = null
    petFileManager = null
  } finally {
    testing.value = false
  }
}



// 预览Base Path文件夹
const previewBasePath = async () => {
  if (!config.basePath) {
    ElMessage.error('请先设置Base Path')
    return
  }

}



// 格式化文件大小
const formatFileSize = (bytes) => {
  if (bytes === 0 || bytes === null || bytes === undefined) return '0 B'
  
  const k = 1024
  const sizes = ['B', 'KB', 'MB', 'GB', 'TB']
  const i = Math.floor(Math.log(bytes) / Math.log(k))
  
  return parseFloat((bytes / Math.pow(k, i)).toFixed(2)) + ' ' + sizes[i]
}

// 获取文件夹类型显示名称
const getFolderTypeDisplayName = (folderType) => {
  const typeMap = {
    'main': '主文件夹',
    'photos': '照片',
    'videos': '视频',
    'documents': '文档',
    'medical': '医疗记录',
    'other': '其他'
  }
  return typeMap[folderType] || folderType
}

// 获取文件夹类型标签颜色
const getFolderTypeTagType = (folderType) => {
  const typeMap = {
    'main': 'primary',
    'photos': 'success',
    'videos': 'warning',
    'documents': 'info',
    'medical': 'danger',
    'other': ''
  }
  return typeMap[folderType] || ''
}

// 格式化日期
const formatDate = (timestamp) => {
  if (!timestamp) return '-'
  const date = new Date(timestamp * 1000)
  return date.toLocaleString('zh-CN')
}

// 文件选择处理
const handleFileSelect = (file) => {
  selectedFile.value = file.raw
  uploadProgress.value = 0
  uploadStatus.value = ''
}

// 检查是否为图片文件
const isImageFile = computed(() => {
  return selectedFile.value && selectedFile.value.type.startsWith('image/')
})

// 面包屑导航计算属性
const breadcrumbItems = computed(() => {
  return navigationHistory.value
})

// 导航方法
const goBack = () => {
  if (navigationHistory.value.length <= 1) return
  
  const current = navigationHistory.value.pop()
  forwardHistory.value.unshift(current)
  
  const previous = navigationHistory.value[navigationHistory.value.length - 1]
  currentFolderId.value = previous.id
  loadFileList(previous.id)
}

const goForward = () => {
  if (forwardHistory.value.length === 0) return
  
  const next = forwardHistory.value.shift()
  navigationHistory.value.push(next)
  
  currentFolderId.value = next.id
  loadFileList(next.id)
}

const goToRoot = () => {
  if (currentFolderId.value === 0) return
  
  // 清空前进历史
  forwardHistory.value = []
  
  // 重置导航历史到根目录
  navigationHistory.value = [{ id: 0, name: '根目录' }]
  currentFolderId.value = 0
  
  loadFileList(0)
}

const navigateToBreadcrumb = (index) => {
  if (index >= navigationHistory.value.length - 1) return
  
  // 将当前位置之后的项目移到前进历史
  const itemsToMove = navigationHistory.value.splice(index + 1)
  forwardHistory.value = itemsToMove.reverse().concat(forwardHistory.value)
  
  const target = navigationHistory.value[index]
  currentFolderId.value = target.id
  loadFileList(target.id)
}

// v1版本上传
const uploadFileV1 = async () => {
  if (!selectedFile.value) {
    ElMessage.error('请先选择文件')
    return
  }

  if (!client) {
    ElMessage.error('请先测试连接')
    return
  }

  uploading.value = true
  uploadProgress.value = 0
  uploadStatus.value = ''

  try {
    const parentId = uploadParentId.value ? parseInt(uploadParentId.value) : 0
    const result = await client.uploadFile(selectedFile.value, selectedFile.value.name, {
      parentFileID: parentId,
      onProgress: (progress) => {
        uploadProgress.value = progress
      }
    })
    
    lastResult.value = result
    uploadProgress.value = 100
    uploadStatus.value = 'success'
    
    ElMessage.success('v1版本上传成功！')
    selectedFile.value = null
    uploadParentId.value = ''
    
    // 清空上传组件
    if (uploadRef.value) {
      uploadRef.value.clearFiles()
    }
    
    // 刷新文件列表
    if (fileList.value.length > 0) {
      loadFileList()
    }
  } catch (error) {
    lastResult.value = { error: error.message }
    uploadStatus.value = 'exception'
    ElMessage.error(`v1版本上传失败：${error.message}`)
  } finally {
    uploading.value = false
  }
}

// v2版本上传
const uploadFileV2 = async () => {
  if (!selectedFile.value) {
    ElMessage.error('请先选择文件')
    return
  }

  if (!client) {
    ElMessage.error('请先测试连接')
    return
  }

  uploading.value = true
  uploadProgress.value = 0
  uploadStatus.value = ''

  try {
    const parentId = uploadParentId.value ? parseInt(uploadParentId.value) : 0
    const result = await client.uploadFileV2(selectedFile.value, selectedFile.value.name, {
      parentFileID: parentId
    })
    
    lastResult.value = result
    uploadProgress.value = 100
    uploadStatus.value = result.success ? 'success' : 'exception'
    
    if (result.success) {
      ElMessage.success(`v2版本上传成功！${result.fallback ? '（使用v1版本备选）' : ''}`)
      selectedFile.value = null
      uploadParentId.value = ''
      
      // 清空上传组件
      if (uploadRef.value) {
        uploadRef.value.clearFiles()
      }
      
      // 刷新文件列表
      if (fileList.value.length > 0) {
        loadFileList()
      }
    } else {
      ElMessage.error(`v2版本上传失败：${result.message}`)
    }
  } catch (error) {
    lastResult.value = { error: error.message }
    uploadStatus.value = 'exception'
    ElMessage.error(`v2版本上传失败：${error.message}`)
  } finally {
    uploading.value = false
  }
}

// 图片上传
const uploadImage = async () => {
  if (!selectedFile.value) {
    ElMessage.error('请先选择文件')
    return
  }

  if (!isImageFile.value) {
    ElMessage.error('只能上传图片文件')
    return
  }

  if (!client) {
    ElMessage.error('请先测试连接')
    return
  }

  uploading.value = true
  uploadProgress.value = 0
  uploadStatus.value = ''

  try {
    const parentId = uploadParentId.value ? parseInt(uploadParentId.value) : 0
    const result = await client.uploadImage(selectedFile.value, {
      parentFileID: parentId
    })
    
    lastResult.value = result
    uploadProgress.value = 100
    uploadStatus.value = result.success ? 'success' : 'exception'
    
    if (result.success) {
      ElMessage.success(`图片上传成功！${result.fallback ? '（使用v1版本备选）' : ''}`)
      selectedFile.value = null
      uploadParentId.value = ''
      
      // 清空上传组件
      if (uploadRef.value) {
        uploadRef.value.clearFiles()
      }
      
      // 刷新文件列表
      if (fileList.value.length > 0) {
        loadFileList()
      }
    } else {
      ElMessage.error(`图片上传失败：${result.message}`)
    }
  } catch (error) {
    lastResult.value = { error: error.message }
    uploadStatus.value = 'exception'
    ElMessage.error(`图片上传失败：${error.message}`)
  } finally {
    uploading.value = false
  }
}

// 加载文件列表
const loadFileList = async (parentIdParam = null, retryCount = 0) => {
  if (!client) {
    ElMessage.error('请先测试连接')
    return
  }

  loading.value = true
  try {
    // 优先使用传入的parentId参数，然后是listParentId，最后是配置中的basePath或根目录
    let parentId = 0
    if (parentIdParam !== null) {
      parentId = parentIdParam
    } else if (listParentId.value) {
      parentId = parseInt(listParentId.value)
    } else if (config.basePath) {
      parentId = parseInt(config.basePath)
    }
    
    // 更新当前文件夹ID
    currentFolderId.value = parentId
    listParentId.value = parentId

    console.log('当前配置的basePath:', config.basePath)
    console.log('使用的parentFileID:', parentId)

    const result = await client.listFiles('/', { parentFileID: parentId, limit: 100 })
    lastResult.value = result

    if (result.success) {
      fileList.value = result.data.fileList || []
      
      // 为文件夹添加类型信息
      const folderTypeMap = {
        '相册图片': 'photos',
        '花费记录': 'expenses', 
        '健康记录': 'health',
        '文档资料': 'documents',
        '事件记录': 'events'
      }
      
      fileList.value = fileList.value.map(item => {
        if (item.type === 1) { // 是文件夹
          const folderType = folderTypeMap[item.filename] || 'main'
          return {
            ...item,
            folderType: folderType
          }
        }
        return item
      })
      
      console.log('API返回的文件列表数据:', fileList.value)
      if (fileList.value.length > 0) {
        console.log('第一个文件的数据结构:', fileList.value[0])
      }
      const folderInfo = parentId === 0 ? '根目录' : `文件夹ID: ${parentId}`
      ElMessage.success(`加载成功，共${fileList.value.length}个项目 (${folderInfo})`)

      // 自动提取当前列表中的文件夹信息
      extractFoldersFromCurrentList()
    } else {
      ElMessage.error(`加载失败：${result.message}`)
      fileList.value = []
      petFolders.value = [] // 清空文件夹选项
    }
  } catch (error) {
    lastResult.value = { error: error.message }

    // 检查是否是频率限制错误
    if (error.message.includes('操作频繁') && retryCount < 3) {
      const delay = (retryCount + 1) * 2000 // 2秒、4秒、6秒
      console.log(`获取文件列表遇到频率限制，${delay/1000}秒后重试 (第${retryCount + 1}次重试)`)
      ElMessage.warning(`操作频繁，${delay/1000}秒后自动重试...`)

      setTimeout(() => {
        loadFileList(parentIdParam, retryCount + 1)
      }, delay)
      return
    }

    ElMessage.error(`加载失败：${error.message}`)
    fileList.value = []
  } finally {
    loading.value = false
  }
}

// 进入文件夹
const enterFolder = (folder) => {
  console.log('进入文件夹:', folder)
  const folderId = folder.fileId || folder.fileID || folder.id
  
  // 清空前进历史（因为我们进入了新的路径）
  forwardHistory.value = []
  
  // 添加到导航历史
  navigationHistory.value.push({
    id: folderId,
    name: folder.filename || folder.name || `文件夹${folderId}`
  })
  
  currentFolderId.value = folderId
  listParentId.value = folderId
  loadFileList(folderId)
}

// 回到基础路径
const goToBasePath = () => {
  listParentId.value = ''
  loadFileList()
}

// 上传到指定文件夹
const uploadToFolder = (folder) => {
  if (!petFileManager) {
    ElMessage.error('请先测试连接')
    return
  }

  if (folder.type !== 1) {
    ElMessage.error('只能上传到文件夹')
    return
  }

  currentUploadFolder.value = folder
  console.log('准备上传到文件夹:', {
    文件夹名称: folder.filename,
    文件夹ID: folder.fileID,
    文件夹类型: folder.type,
    当前路径: listParentId.value,
    完整文件夹信息: folder
  })

  // 触发文件选择
  if (folderUploadRef.value) {
    folderUploadRef.value.$el.querySelector('input').click()
  }
}

// 处理文件夹上传文件选择
const handleFolderFileSelect = (file, fileList) => {
  console.log('选择的文件:', file)
  console.log('当前上传文件夹:', currentUploadFolder.value)

  if (!currentUploadFolder.value) {
    ElMessage.error('未选择目标文件夹')
    return
  }

  folderUploadFiles.value = fileList

  // 立即开始上传
  uploadFilesToFolder()
}

// 上传文件到指定文件夹
const uploadFilesToFolder = async () => {
  if (!folderUploadFiles.value.length || !currentUploadFolder.value) {
    return
  }

  uploading.value = true
  uploadProgress.value = 0
  uploadStatus.value = ''

  try {
    const folderName = currentUploadFolder.value.filename

    // 简化上传逻辑：直接使用文件夹ID上传，不依赖复杂的宠物名称解析
    const targetFolderId = currentUploadFolder.value.fileID

    ElMessage.info(`开始上传 ${folderUploadFiles.value.length} 个文件到 "${folderName}" 文件夹`)

    let successCount = 0
    let failCount = 0
    const results = []

    for (let i = 0; i < folderUploadFiles.value.length; i++) {
      const fileItem = folderUploadFiles.value[i]
      const file = fileItem.raw

      try {
        console.log(`上传文件 ${i + 1}/${folderUploadFiles.value.length}: ${file.name}`)

        // 更新进度
        uploadProgress.value = Math.round(((i + 1) / folderUploadFiles.value.length) * 100)

        // 直接使用client.uploadFile上传到指定文件夹ID
        console.log('上传参数:', {
          文件名: file.name,
          目标文件夹ID: targetFolderId,
          文件夹名称: folderName
        })

        const result = await uploadFileWithRetry(file, targetFolderId)

        if (result.success) {
          successCount++
          results.push({
            fileName: file.name,
            status: 'success',
            fileId: result.fileId
          })
          console.log(`文件 "${file.name}" 上传成功`)
        } else {
          failCount++
          results.push({
            fileName: file.name,
            status: 'failed',
            error: result.message || '上传失败'
          })
          console.error(`文件 "${file.name}" 上传失败:`, result.message)
        }

        // 添加延迟避免频率限制
        if (i < folderUploadFiles.value.length - 1) {
          await delay(2000) // 增加延迟到2秒
        }

      } catch (error) {
        failCount++
        results.push({
          fileName: file.name,
          status: 'failed',
          error: error.message
        })
        console.error(`文件 "${file.name}" 上传异常:`, error)
      }
    }

    // 显示结果
    if (successCount > 0) {
      uploadStatus.value = 'success'
      ElMessage.success(`上传完成！成功: ${successCount}个，失败: ${failCount}个`)
    } else {
      uploadStatus.value = 'exception'
      ElMessage.error(`上传失败！失败: ${failCount}个`)
    }

    // 更新结果显示
    lastResult.value = {
      action: 'uploadToFolder',
      targetFolder: folderName,
      summary: `成功: ${successCount}个，失败: ${failCount}个`,
      details: results
    }

    // 刷新文件列表
    loadFileList()

  } catch (error) {
    uploadStatus.value = 'exception'
    ElMessage.error(`上传失败: ${error.message}`)
    lastResult.value = {
      action: 'uploadToFolder',
      error: error.message
    }
  } finally {
    uploading.value = false
    // 清理状态
    folderUploadFiles.value = []
    currentUploadFolder.value = null

    // 重置上传组件
    if (folderUploadRef.value) {
      folderUploadRef.value.clearFiles()
    }
  }
}

// 获取宠物列表
const fetchPets = async () => {
  try {
    const { data: { user } } = await supabase.auth.getUser()
    if (!user) {
      ElMessage.error('请先登录')
      return []
    }

    const { data, error } = await supabase
      .from('pets')
      .select('*')
      .eq('user_id', user.id)
      .order('created_at', { ascending: true })

    if (error) throw error

    pets.value = data || []
    console.log('获取到宠物列表:', pets.value)
    return pets.value
  } catch (error) {
    console.error('获取宠物列表失败:', error)
    ElMessage.error(`获取宠物列表失败: ${error.message}`)
    return []
  }
}

// 延迟函数
const delay = (ms) => new Promise(resolve => setTimeout(resolve, ms))

// 带重试的上传函数
const uploadFileWithRetry = async (file, targetFolderId, maxRetries = 3) => {
  for (let attempt = 1; attempt <= maxRetries; attempt++) {
    try {
      // 修复：正确传递parentFileID参数
      const result = await client.uploadFile(file, '/', {
        parentFileID: targetFolderId
      })
      return result
    } catch (error) {
      console.log(`上传尝试 ${attempt}/${maxRetries} 失败:`, error.message)

      // 如果是频率限制错误，等待更长时间后重试
      if (error.message.includes('频繁') || error.message.includes('稍后')) {
        if (attempt < maxRetries) {
          const waitTime = attempt * 3000 // 递增等待时间：3秒、6秒、9秒
          console.log(`检测到频率限制，等待 ${waitTime/1000} 秒后重试...`)
          await delay(waitTime)
          continue
        }
      }

      // 如果不是频率限制错误，或者已经是最后一次尝试，直接抛出错误
      if (attempt === maxRetries) {
        throw error
      }

      // 其他错误也等待一下再重试
      await delay(1000)
    }
  }
}

// 新的上传功能方法
// 处理新文件选择
const handleNewFileSelect = (file, fileList) => {
  selectedFiles.value = fileList.map(item => item.raw)
  console.log('选择的文件:', selectedFiles.value)
}

// 移除文件
const removeFile = (index) => {
  selectedFiles.value.splice(index, 1)
}

// 从当前文件列表中提取文件夹信息
const extractFoldersFromCurrentList = () => {
  const folders = []

  // 从当前文件列表中筛选文件夹
  const currentFolders = fileList.value.filter(item => item.type === 1)

  // 文件夹类型映射
  const folderTypeMap = {
    '相册图片': 'photos',
    '花费记录': 'expenses',
    '健康记录': 'health',
    '文档资料': 'documents',
    '事件记录': 'events'
  }

  for (const folder of currentFolders) {
    const folderType = folderTypeMap[folder.filename]

    if (folderType) {
      // 这是一个宠物的子文件夹
      // 尝试获取当前宠物名称
      const petName = getCurrentPetNameSimple()

      // 只有当能够获取到有效的宠物名称时，才添加到文件夹列表
      if (petName) {
        folders.push({
          label: `${petName}/${folder.filename}`,
          value: folder.fileID,
          petName: petName,
          folderType: folderType,
          displayName: folder.filename
        })
      } else {
        console.warn(`无法获取宠物名称，跳过文件夹: ${folder.filename}`)
      }
    } else {
      // 这可能是宠物主文件夹
      folders.push({
        label: folder.filename,
        value: folder.fileID,
        petName: folder.filename,
        folderType: 'main',
        displayName: folder.filename
      })
    }
  }

  petFolders.value = folders
  console.log('从当前列表提取的文件夹:', folders)
}

// 简化版获取当前宠物名称
const getCurrentPetNameSimple = () => {
  // 优先从localStorage获取当前选中的宠物
  const currentPetId = localStorage.getItem('currentPetId')
  if (currentPetId && pets.value && pets.value.length > 0) {
    const currentPet = pets.value.find(pet => pet.id.toString() === currentPetId)
    if (currentPet) {
      return currentPet.name
    }
  }

  // 如果只有一个宠物，直接返回
  if (pets.value && pets.value.length === 1) {
    return pets.value[0].name
  }

  // 从文件列表中查找可能的宠物名称
  // 如果当前目录包含标准宠物文件夹，说明我们在宠物目录中
  const standardFolders = ['相册图片', '花费记录', '健康记录', '文档资料', '事件记录']
  const hasStandardFolders = fileList.value.some(item =>
    item.type === 1 && standardFolders.includes(item.filename)
  )

  if (hasStandardFolders && pets.value && pets.value.length > 0) {
    // 返回第一个宠物名称作为默认值
    return pets.value[0].name
  }

  // 如果有宠物列表，返回第一个宠物
  if (pets.value && pets.value.length > 0) {
    return pets.value[0].name
  }

  return null
}

// 加载宠物文件夹列表（备用方法）
const loadPetFolders = async () => {
  if (!petFileManager) {
    ElMessage.error('请先测试连接')
    return
  }

  loadingFolders.value = true
  try {
    const folders = await petFileManager.getAllPetFolders()
    petFolders.value = folders
    console.log('加载的宠物文件夹:', folders)
  } catch (error) {
    console.error('加载宠物文件夹失败:', error)
    ElMessage.error(`加载文件夹列表失败: ${error.message}`)
  } finally {
    loadingFolders.value = false
  }
}

// 开始上传
const startUpload = async () => {
  if (!selectedFiles.value.length) {
    ElMessage.error('请先选择文件')
    return
  }

  if (!selectedFolderId.value) {
    ElMessage.error('请选择目标文件夹')
    return
  }

  if (!petFileManager) {
    ElMessage.error('请先测试连接')
    return
  }

  uploading.value = true
  uploadProgress.value = 0
  uploadStatus.value = ''

  try {
    // 找到选中的文件夹信息
    const targetFolder = petFolders.value.find(f => f.value === selectedFolderId.value)
    if (!targetFolder) {
      throw new Error('未找到目标文件夹信息')
    }

    // 验证宠物名称是否有效
    if (!targetFolder.petName || targetFolder.petName === 'Unknown') {
      throw new Error('无法确定目标宠物，请确保已正确加载宠物信息')
    }

    ElMessage.info(`开始上传 ${selectedFiles.value.length} 个文件到 "${targetFolder.label}"`)

    let successCount = 0
    let failCount = 0
    const results = []

    for (let i = 0; i < selectedFiles.value.length; i++) {
      const file = selectedFiles.value[i]

      try {
        console.log(`上传文件 ${i + 1}/${selectedFiles.value.length}: ${file.name}`)

        // 更新进度
        uploadProgress.value = Math.round(((i + 1) / selectedFiles.value.length) * 100)

        // 使用PetFileManager上传文件到指定文件夹
        const result = await petFileManager.uploadFileToPetFolder(
          targetFolder.petName,
          targetFolder.folderType,
          file
        )

        if (result.success) {
          successCount++
          results.push({
            fileName: file.name,
            status: 'success',
            fileId: result.data?.fileID,
            message: '上传成功'
          })
          console.log(`文件 "${file.name}" 上传成功`)
        } else {
          failCount++
          results.push({
            fileName: file.name,
            status: 'failed',
            message: result.message || '上传失败'
          })
          console.error(`文件 "${file.name}" 上传失败:`, result.message)
        }

        // 添加延迟避免频率限制
        if (i < selectedFiles.value.length - 1) {
          await delay(1000)
        }

      } catch (error) {
        failCount++
        results.push({
          fileName: file.name,
          status: 'failed',
          message: error.message || '上传异常'
        })
        console.error(`文件 "${file.name}" 上传异常:`, error)
      }
    }

    uploadStatus.value = failCount === 0 ? 'success' : 'exception'

    if (successCount > 0) {
      ElMessage.success(`上传完成！成功: ${successCount}个，失败: ${failCount}个`)
    } else {
      ElMessage.error(`上传失败！失败: ${failCount}个`)
    }

    // 更新结果显示
    lastResult.value = {
      action: 'newUpload',
      targetFolder: targetFolder.label,
      summary: `成功: ${successCount}个，失败: ${failCount}个`,
      details: results
    }

    // 清理状态
    selectedFiles.value = []
    selectedFolderId.value = ''
    if (newUploadRef.value) {
      newUploadRef.value.clearFiles()
    }

    // 刷新文件列表
    loadFileList()

  } catch (error) {
    uploadStatus.value = 'exception'
    ElMessage.error(`上传失败: ${error.message}`)
    lastResult.value = {
      action: 'newUpload',
      error: error.message
    }
  } finally {
    uploading.value = false
  }
}

// 初始化宠物存储结构
const initializePetStorage = async () => {
  if (!petFileManager) {
    ElMessage.error('请先测试连接')
    return
  }

  creating.value = true
  try {
    // 获取宠物列表
    const petList = await petFileManager.getUserPets()
    if (petList.length === 0) {
      ElMessage.warning('没有找到宠物，请先添加宠物')
      return
    }

    let createdCount = 0
    let existingCount = 0
    const results = []

    ElMessage.info(`开始初始化 ${petList.length} 个宠物的存储结构，请耐心等待...`)

    for (let i = 0; i < petList.length; i++) {
      const pet = petList[i]
      try {
        console.log(`处理宠物 ${i + 1}/${petList.length}: ${pet.name}`)

        // 添加延迟避免频率限制
        if (i > 0) {
          console.log('等待2秒避免频率限制...')
          await delay(2000)
        }

        // 使用PetFileManager初始化宠物文件夹
        const result = await petFileManager.initializePetFolders(pet)

        if (result.existed) {
          console.log(`宠物 "${pet.name}" 的文件夹已存在，跳过创建`)
          existingCount++
          results.push({
            petName: pet.name,
            status: 'existing',
            message: '文件夹已存在',
            data: result.data
          })
        } else if (result.success) {
          console.log(`宠物 "${pet.name}" 的文件夹创建成功`)
          createdCount++
          
          // 构建详细的状态信息
          let statusMessage = '文件夹创建成功'
          if (result.mainFolderExisted && result.subFoldersCreated > 0) {
            statusMessage = `主文件夹已存在，新创建了 ${result.subFoldersCreated} 个子文件夹`
          } else if (!result.mainFolderExisted && result.subFoldersCreated > 0) {
            statusMessage = `创建了主文件夹和 ${result.subFoldersCreated} 个子文件夹`
          } else if (result.mainFolderExisted && result.subFoldersCreated === 0) {
            statusMessage = '主文件夹已存在，所有子文件夹也已存在'
          }
          
          results.push({
            petName: pet.name,
            status: 'created',
            message: statusMessage,
            mainFolderExisted: result.mainFolderExisted,
            subFoldersCreated: result.subFoldersCreated,
            subFoldersExisted: result.subFoldersExisted,
            data: result.data
          })
        } else {
          console.error(`宠物 "${pet.name}" 的文件夹创建失败`)
          results.push({
            petName: pet.name,
            status: 'failed',
            message: '文件夹创建失败'
          })
        }

        console.log(`宠物 "${pet.name}" 文件夹结构处理完成`)

      } catch (error) {
        console.error(`创建宠物 "${pet.name}" 文件夹失败:`, error)
        results.push({
          petName: pet.name,
          status: 'failed',
          error: error.message
        })
      }
    }

    // 显示结果
    if (createdCount > 0) {
      const successMessage = `存储初始化完成！新创建: ${createdCount}个，已存在: ${existingCount}个`
      ElMessage.success(successMessage)

      // 更新最后结果显示
      lastResult.value = {
        action: 'initializePetStorage',
        summary: successMessage,
        created: createdCount,
        existing: existingCount,
        details: results
      }
    } else {
      ElMessage.info('所有宠物文件夹都已存在，无需创建')
      lastResult.value = {
        action: 'initializePetStorage',
        summary: '所有文件夹都已存在',
        existing: existingCount,
        details: results
      }
    }

    // 刷新文件列表
    loadFileList()

  } catch (error) {
    console.error('初始化宠物存储失败:', error)
    ElMessage.error(`初始化失败: ${error.message}`)
    lastResult.value = {
      action: 'initializePetStorage',
      error: error.message
    }
  } finally {
    creating.value = false
  }
}







// 启用直链空间
const enableDirectLink = async () => {
  if (!directLinkFolderId.value) {
    ElMessage.error('请输入文件夹ID')
    return
  }

  if (!client) {
    ElMessage.error('请先测试连接')
    return
  }

  directLinkLoading.value = true
  try {
    const result = await client.enableDirectLink(parseInt(directLinkFolderId.value))
    lastResult.value = result

    if (result.code === 0) {
      ElMessage.success('直链空间启用成功')
    } else {
      ElMessage.error(`启用失败：${result.message}`)
    }
  } catch (error) {
    lastResult.value = { error: error.message }
    ElMessage.error(`启用失败：${error.message}`)
  } finally {
    directLinkLoading.value = false
  }
}

// 禁用直链空间
const disableDirectLink = async () => {
  if (!directLinkFolderId.value) {
    ElMessage.error('请输入文件夹ID')
    return
  }

  if (!client) {
    ElMessage.error('请先测试连接')
    return
  }

  directLinkLoading.value = true
  try {
    const result = await client.disableDirectLink(parseInt(directLinkFolderId.value))
    lastResult.value = result

    if (result.code === 0) {
      ElMessage.success('直链空间禁用成功')
    } else {
      ElMessage.error(`禁用失败：${result.message}`)
    }
  } catch (error) {
    lastResult.value = { error: error.message }
    ElMessage.error(`禁用失败：${error.message}`)
  } finally {
    directLinkLoading.value = false
  }
}

// 检查直链空间状态
const checkDirectLinkStatus = async () => {
  if (!directLinkFolderId.value) {
    ElMessage.error('请输入文件夹ID')
    return
  }

  if (!client) {
    ElMessage.error('请先测试连接')
    return
  }

  directLinkLoading.value = true
  try {
    const result = await client.checkDirectLinkStatus(parseInt(directLinkFolderId.value))
    lastResult.value = result

    if (result.code === 0) {
      const status = result.data?.enabled ? '已启用' : '未启用'
      ElMessage.success(`直链状态：${status}`)
    } else {
      ElMessage.error(`检查失败：${result.message}`)
    }
  } catch (error) {
    lastResult.value = { error: error.message }
    ElMessage.error(`检查失败：${error.message}`)
  } finally {
    directLinkLoading.value = false
  }
}

// 获取直链URL
const getDirectLinkUrl = async () => {
  if (!directLinkFolderId.value) {
    ElMessage.error('请输入文件夹ID')
    return
  }

  if (!client) {
    ElMessage.error('请先测试连接')
    return
  }

  directLinkLoading.value = true
  try {
    const result = await client.getDirectLinkUrl(parseInt(directLinkFolderId.value))
    lastResult.value = result

    if (result.code === 0 && result.data?.url) {
      ElMessage.success('直链URL获取成功')
      // 可选：复制到剪贴板
      if (navigator.clipboard) {
        navigator.clipboard.writeText(result.data.url)
        ElMessage.info('直链URL已复制到剪贴板')
      }
    } else {
      ElMessage.error(`获取失败：${result.message}`)
    }
  } catch (error) {
    lastResult.value = { error: error.message }
    ElMessage.error(`获取失败：${error.message}`)
  } finally {
    directLinkLoading.value = false
  }
}

// 获取单个文件的直链
const getDirectLink = async (file) => {
  if (!client) {
    ElMessage.error('请先测试连接')
    return
  }

  if (file.type !== 0) {
    ElMessage.error('只能获取文件的直链，不能获取文件夹的直链')
    return
  }

  // 设置加载状态
  file.gettingDirectLink = true

  try {
    console.log('获取文件直链，fileID:', file.id)
    
    // 先尝试获取直链URL
    const result = await client.getDirectLinkUrl(parseInt(file.id))
    
    if (result.code === 0 && result.data?.url) {
      // 直链获取成功
      file.directLink = result.data.url
      ElMessage.success(`文件 "${file.filename}" 直链获取成功`)
      
      // 可选：复制到剪贴板
      if (navigator.clipboard) {
        try {
          await navigator.clipboard.writeText(result.data.url)
          ElMessage.info('直链已复制到剪贴板')
        } catch (clipboardError) {
          console.warn('复制到剪贴板失败:', clipboardError)
        }
      }
    } else if (result.code === 40001 || result.message?.includes('直链空间未启用')) {
      // 直链空间未启用，尝试启用
      ElMessage.warning('直链空间未启用，正在尝试启用...')
      
      const enableResult = await client.enableDirectLink(parseInt(file.id))
      
      if (enableResult.code === 0) {
        ElMessage.success('直链空间启用成功，正在获取直链...')
        
        // 等待一下再获取直链
        await new Promise(resolve => setTimeout(resolve, 1000))
        
        const retryResult = await client.getDirectLinkUrl(parseInt(file.id))
        
        if (retryResult.code === 0 && retryResult.data?.url) {
          file.directLink = retryResult.data.url
          ElMessage.success(`文件 "${file.filename}" 直链获取成功`)
          
          // 复制到剪贴板
          if (navigator.clipboard) {
            try {
              await navigator.clipboard.writeText(retryResult.data.url)
              ElMessage.info('直链已复制到剪贴板')
            } catch (clipboardError) {
              console.warn('复制到剪贴板失败:', clipboardError)
            }
          }
        } else {
          ElMessage.error(`启用直链空间后仍无法获取直链：${retryResult.message}`)
        }
      } else {
        ElMessage.error(`启用直链空间失败：${enableResult.message}`)
      }
    } else {
      ElMessage.error(`获取直链失败：${result.message}`)
    }
  } catch (error) {
    console.error('获取直链异常:', error)
    ElMessage.error(`获取直链失败：${error.message}`)
  } finally {
    file.gettingDirectLink = false
  }
}

// 检查是否为图片文件（根据文件名）
const isImageFileByName = (filename) => {
  if (!filename) return false
  const imageExtensions = ['.jpg', '.jpeg', '.png', '.gif', '.webp', '.bmp', '.svg']
  const ext = filename.toLowerCase().substring(filename.lastIndexOf('.'))
  return imageExtensions.includes(ext)
}

// 获取直链并支持图床功能
const getDirectLinkWithImageBed = async (file) => {
  if (!client) {
    ElMessage.error('请先测试连接')
    return
  }

  if (file.type !== 0) {
    ElMessage.error('只能获取文件的直链，不能获取文件夹的直链')
    return
  }

  // 设置加载状态
  file.gettingDirectLink = true

  try {
    console.log('获取文件直链，fileID:', file.id)
    
    // 检查是否为图片文件
    const isImage = isImageFileByName(file.filename)
    
    if (isImage) {
      console.log('检测到图片文件，尝试使用图床功能')
      
      // 对于图片文件，尝试使用图床功能
      try {
        // 首先检查是否有图床实例
        if (client.imageBed) {
          const imageUrl = await client.imageBed.getImageDirectUrl(parseInt(file.id))
          if (imageUrl) {
            file.directLink = imageUrl
            ElMessage.success(`图片 "${file.filename}" 图床链接获取成功`)
            
            // 复制到剪贴板
            if (navigator.clipboard) {
              try {
                await navigator.clipboard.writeText(imageUrl)
                ElMessage.info('图床链接已复制到剪贴板')
              } catch (clipboardError) {
                console.warn('复制到剪贴板失败:', clipboardError)
              }
            }
            return
          }
        }
      } catch (imageBedError) {
        console.warn('图床功能失败，回退到普通直链:', imageBedError)
      }
    }
    
    // 回退到普通直链获取
    const result = await client.getDirectLinkUrl(parseInt(file.id))
    
    if (result.code === 0 && result.data?.url) {
      // 直链获取成功
      file.directLink = result.data.url
      const linkType = isImage ? '图片直链' : '文件直链'
      ElMessage.success(`${linkType} "${file.filename}" 获取成功`)
      
      // 复制到剪贴板
      if (navigator.clipboard) {
        try {
          await navigator.clipboard.writeText(result.data.url)
          ElMessage.info('直链已复制到剪贴板')
        } catch (clipboardError) {
          console.warn('复制到剪贴板失败:', clipboardError)
        }
      }
    } else if (result.code === 40001 || result.message?.includes('直链空间未启用')) {
      // 直链空间未启用，尝试启用
      ElMessage.warning('直链空间未启用，正在尝试启用...')
      
      const enableResult = await client.enableDirectLink(parseInt(file.id))
      
      if (enableResult.code === 0) {
        ElMessage.success('直链空间启用成功，正在获取直链...')
        
        // 等待一下再获取直链
        await new Promise(resolve => setTimeout(resolve, 1000))
        
        const retryResult = await client.getDirectLinkUrl(parseInt(file.id))
        
        if (retryResult.code === 0 && retryResult.data?.url) {
          file.directLink = retryResult.data.url
          const linkType = isImage ? '图片直链' : '文件直链'
          ElMessage.success(`${linkType} "${file.filename}" 获取成功`)
          
          // 复制到剪贴板
          if (navigator.clipboard) {
            try {
              await navigator.clipboard.writeText(retryResult.data.url)
              ElMessage.info('直链已复制到剪贴板')
            } catch (clipboardError) {
              console.warn('复制到剪贴板失败:', clipboardError)
            }
          }
        } else {
          ElMessage.error(`启用直链空间后仍无法获取直链：${retryResult.message}`)
        }
      } else {
        ElMessage.error(`启用直链空间失败：${enableResult.message}`)
      }
    } else {
      ElMessage.error(`获取直链失败：${result.message}`)
    }
  } catch (error) {
    console.error('获取直链异常:', error)
    ElMessage.error(`获取直链失败：${error.message}`)
  } finally {
    file.gettingDirectLink = false
  }
}

// 测试下载API是否收费
const testDownloadApi = async (file) => {
  if (!client) {
    ElMessage.error('请先测试连接')
    return
  }

  // 设置测试状态
  file.testingDownload = true
  file.downloadTestResult = null

  try {
    console.log(`开始测试文件 "${file.filename}" 的下载API...`)
    
    // 步骤1: 获取下载链接
    ElMessage.info(`正在获取文件 "${file.filename}" 的下载链接...`)
    
    const downloadResult = await client.getDownloadUrl(parseInt(file.id))
    
    if (!downloadResult) {
      throw new Error('获取下载链接失败：返回结果为空')
    }
    
    console.log('下载API响应:', downloadResult)
    
    // 步骤2: 分析响应判断是否收费
    let isFree = null
    let analysisDetails = []
    
    // 检查响应中的收费相关信息
    if (typeof downloadResult === 'string') {
      // 如果返回的是直接的URL字符串
      isFree = true
      analysisDetails.push('返回直接下载链接，判断为免费')
    } else if (downloadResult && typeof downloadResult === 'object') {
      // 检查常见的收费标识字段
      const freeIndicators = [
        downloadResult.downloadUrl,
        downloadResult.url,
        downloadResult.link
      ].filter(Boolean)
      
      const chargeIndicators = [
        downloadResult.needVip,
        downloadResult.requirePremium,
        downloadResult.payRequired,
        downloadResult.vipOnly,
        downloadResult.premium
      ].some(indicator => indicator === true)
      
      if (freeIndicators.length > 0 && !chargeIndicators) {
        isFree = true
        analysisDetails.push('返回下载链接且无收费标识，判断为免费')
      } else if (chargeIndicators) {
        isFree = false
        analysisDetails.push('检测到收费标识，判断为收费')
      } else {
        analysisDetails.push('无法明确判断是否收费')
      }
      
      // 检查错误信息中的收费提示
      if (downloadResult.message) {
        const message = downloadResult.message.toLowerCase()
        if (message.includes('vip') || message.includes('premium') || 
            message.includes('会员') || message.includes('付费') ||
            message.includes('升级') || message.includes('订阅')) {
          isFree = false
          analysisDetails.push(`错误信息包含收费提示: ${downloadResult.message}`)
        }
      }
    }
    
    // 步骤3: 尝试访问下载链接（如果有的话）
    const downloadUrl = downloadResult?.downloadUrl || downloadResult?.url || downloadResult
    if (typeof downloadUrl === 'string' && downloadUrl.startsWith('http')) {
      try {
        console.log('尝试访问下载链接:', downloadUrl)
        
        // 使用HEAD请求检查链接可访问性
        const response = await fetch(downloadUrl, { 
          method: 'HEAD',
          mode: 'no-cors' // 避免CORS问题
        })
        
        analysisDetails.push(`下载链接可访问 (${response.status || '未知状态'})`)
        
        if (isFree === null) {
          isFree = true
          analysisDetails.push('下载链接可直接访问，判断为免费')
        }
      } catch (fetchError) {
        console.warn('访问下载链接失败:', fetchError)
        analysisDetails.push(`下载链接访问失败: ${fetchError.message}`)
      }
    }
    
    // 设置测试结果
    file.downloadTestResult = {
      success: true,
      isFree: isFree,
      downloadUrl: downloadUrl,
      analysisDetails: analysisDetails,
      rawResponse: downloadResult
    }
    
    // 显示结果消息
    const resultMessage = isFree === true ? '下载API免费' : 
                         isFree === false ? '下载API收费' : 
                         '无法确定是否收费'
    
    ElMessage.success(`文件 "${file.filename}" 下载API测试完成：${resultMessage}`)
    
    // 输出详细分析到控制台
    console.log('下载API测试结果:', {
      文件名: file.filename,
      文件ID: file.id,
      是否免费: isFree,
      下载链接: downloadUrl,
      分析详情: analysisDetails,
      原始响应: downloadResult
    })
    
    // 步骤4: 如果API免费且有有效下载链接，根据文件类型决定预览或下载
    if (isFree === true && downloadUrl && typeof downloadUrl === 'string' && downloadUrl.startsWith('http')) {
      try {
        // 获取正确的文件名：优先使用API返回的文件名，其次使用文件列表中的文件名
        let correctFileName = downloadResult?.fileName || 
                             downloadResult?.filename || 
                             downloadResult?.name || 
                             file.filename || 
                             'download'
        
        // 处理文件名编码问题
        try {
          // 如果文件名包含乱码，尝试解码
          if (correctFileName && typeof correctFileName === 'string') {
            // 检查是否包含URL编码
            if (correctFileName.includes('%')) {
              correctFileName = decodeURIComponent(correctFileName)
            }
            // 移除可能的非法字符
            correctFileName = correctFileName.replace(/[<>:"/\\|?*]/g, '_')
          }
        } catch (decodeError) {
          console.warn('文件名解码失败，使用原始文件名:', decodeError)
        }
        
        console.log('文件名处理结果:', {
          原始API返回: downloadResult?.fileName,
          文件列表名称: file.filename,
          最终使用: correctFileName
        })
        
        // 检测文件类型
        const fileExtension = correctFileName.toLowerCase().split('.').pop()
        const imageExtensions = ['jpg', 'jpeg', 'png', 'gif', 'bmp', 'webp', 'svg', 'ico']
        const videoExtensions = ['mp4', 'avi', 'mov', 'wmv', 'flv', 'webm', 'mkv', 'm4v', '3gp', 'ogv']
        const isImage = imageExtensions.includes(fileExtension)
        const isVideo = videoExtensions.includes(fileExtension)
        
        if (isImage) {
          // 图片文件：下载后在新窗口中预览
          ElMessage.info(`正在预览图片 "${correctFileName}"...`)
          
          try {
            // 下载图片数据
            const response = await fetch(downloadUrl)
            if (!response.ok) {
              throw new Error(`下载失败: ${response.status} ${response.statusText}`)
            }
            
            const blob = await response.blob()
            const imageUrl = URL.createObjectURL(blob)
            
            // 在新窗口中打开图片预览
            const previewWindow = window.open('', '_blank')
            if (previewWindow) {
              previewWindow.document.write(`
                <html>
                  <head>
                    <title>图片预览 - ${correctFileName}</title>
                    <style>
                      body { margin: 0; padding: 20px; background: #f0f0f0; display: flex; justify-content: center; align-items: center; min-height: 100vh; }
                      img { max-width: 100%; max-height: 100%; object-fit: contain; box-shadow: 0 4px 8px rgba(0,0,0,0.1); }
                      .title { position: fixed; top: 10px; left: 20px; background: rgba(0,0,0,0.7); color: white; padding: 5px 10px; border-radius: 4px; }
                    </style>
                  </head>
                  <body>
                    <div class="title">${correctFileName}</div>
                    <img src="${imageUrl}" alt="${correctFileName}" onload="URL.revokeObjectURL('${imageUrl}')">
                  </body>
                </html>
              `)
              previewWindow.document.close()
              
              ElMessage.success(`图片 "${correctFileName}" 已在新窗口中打开预览`)
              analysisDetails.push(`图片文件已在新窗口预览，文件名: ${correctFileName}`)
              
              // 更新测试结果
              file.downloadTestResult.previewStarted = true
              file.downloadTestResult.downloadFileName = correctFileName
              file.downloadTestResult.fileType = 'image'
            } else {
              throw new Error('无法打开预览窗口，可能被浏览器阻止')
            }
          } catch (previewError) {
            console.error('图片预览失败，改为下载:', previewError)
            ElMessage.warning(`图片预览失败，改为下载文件: ${previewError.message}`)
            
            // 预览失败时改为下载
            const link = document.createElement('a')
            link.href = downloadUrl
            link.download = correctFileName
            link.style.display = 'none'
            
            document.body.appendChild(link)
            link.click()
            
            setTimeout(() => {
              document.body.removeChild(link)
            }, 100)
            
            analysisDetails.push(`图片预览失败，已改为下载: ${previewError.message}`)
            file.downloadTestResult.downloadStarted = true
            file.downloadTestResult.downloadFileName = correctFileName
            file.downloadTestResult.fileType = 'image'
          }
        } else if (isVideo) {
          // 视频文件：在新窗口中预览播放
          ElMessage.info(`正在预览视频 "${correctFileName}"...`)
          
          try {
            // 创建视频预览窗口
            const previewWindow = window.open('', '_blank')
            if (previewWindow) {
              previewWindow.document.write(`
                <html>
                  <head>
                    <title>视频预览 - ${correctFileName}</title>
                    <style>
                      body { 
                        margin: 0; 
                        padding: 20px; 
                        background: #000; 
                        display: flex; 
                        flex-direction: column;
                        justify-content: center; 
                        align-items: center; 
                        min-height: 100vh; 
                        font-family: Arial, sans-serif;
                      }
                      .title { 
                        color: white; 
                        margin-bottom: 20px; 
                        padding: 10px 20px; 
                        background: rgba(255,255,255,0.1); 
                        border-radius: 8px;
                        text-align: center;
                      }
                      video { 
                        max-width: 90vw; 
                        max-height: 70vh; 
                        border-radius: 8px;
                        box-shadow: 0 4px 20px rgba(0,0,0,0.5);
                      }
                      .controls {
                        margin-top: 20px;
                        text-align: center;
                      }
                      .download-btn {
                        background: #409eff;
                        color: white;
                        border: none;
                        padding: 10px 20px;
                        border-radius: 4px;
                        cursor: pointer;
                        text-decoration: none;
                        display: inline-block;
                        margin: 0 10px;
                      }
                      .download-btn:hover {
                        background: #66b1ff;
                      }
                      .error {
                        color: #f56c6c;
                        text-align: center;
                        padding: 20px;
                      }
                    </style>
                  </head>
                  <body>
                    <div class="title">${correctFileName}</div>
                    <video controls preload="metadata" id="videoPlayer">
                      <source src="${downloadUrl}" type="video/${fileExtension}">
                      <p class="error">您的浏览器不支持视频播放。</p>
                    </video>
                    <div class="controls">
                      <a href="${downloadUrl}" download="${correctFileName}" class="download-btn">下载视频</a>
                    </div>
                    <script>
                      const video = document.getElementById('videoPlayer');
                      video.addEventListener('error', function(e) {
                        console.error('视频加载失败:', e);
                        document.body.innerHTML = '<div class="error"><h2>视频加载失败</h2><p>可能是网络问题或视频格式不支持</p><a href="' + '${downloadUrl}' + '" download="' + '${correctFileName}' + '" class="download-btn">直接下载</a></div>';
                      });
                    <\/script>
                  <\/body>
                <\/html>
              `)
              previewWindow.document.close()
              
              ElMessage.success(`视频 "${correctFileName}" 已在新窗口中打开预览`)
              analysisDetails.push(`视频文件已在新窗口预览，文件名: ${correctFileName}`)
              
              // 更新测试结果
              file.downloadTestResult.previewStarted = true
              file.downloadTestResult.downloadFileName = correctFileName
              file.downloadTestResult.fileType = 'video'
            } else {
              throw new Error('无法打开预览窗口，可能被浏览器阻止')
            }
          } catch (previewError) {
            console.error('视频预览失败，改为下载:', previewError)
            ElMessage.warning(`视频预览失败，改为下载文件: ${previewError.message}`)
            
            // 预览失败时改为下载
            const link = document.createElement('a')
            link.href = downloadUrl
            link.download = correctFileName
            link.style.display = 'none'
            
            document.body.appendChild(link)
            link.click()
            
            setTimeout(() => {
              document.body.removeChild(link)
            }, 100)
            
            analysisDetails.push(`视频预览失败，已改为下载: ${previewError.message}`)
            file.downloadTestResult.downloadStarted = true
            file.downloadTestResult.downloadFileName = correctFileName
            file.downloadTestResult.fileType = 'video'
          }
        } else {
          // 非图片文件：直接下载
          ElMessage.info(`开始下载文件 "${correctFileName}"...`)
          
          // 创建一个隐藏的下载链接并触发下载
          const link = document.createElement('a')
          link.href = downloadUrl
          link.download = correctFileName
          link.style.display = 'none'
          
          // 添加到DOM并触发点击
          document.body.appendChild(link)
          link.click()
          
          // 清理DOM
          setTimeout(() => {
            document.body.removeChild(link)
          }, 100)
          
          ElMessage.success(`文件 "${correctFileName}" 下载已开始`)
          analysisDetails.push(`自动触发文件下载，使用文件名: ${correctFileName}`)
          
          // 更新测试结果
          file.downloadTestResult.downloadStarted = true
          file.downloadTestResult.downloadFileName = correctFileName
          file.downloadTestResult.fileType = 'file'
        }
        
      } catch (downloadError) {
        console.error('自动下载失败:', downloadError)
        ElMessage.warning(`下载链接获取成功，但自动下载失败：${downloadError.message}`)
        analysisDetails.push(`自动下载失败: ${downloadError.message}`)
        
        // 提供手动下载选项
        ElMessage({
          message: `请手动复制下载链接：${downloadUrl}`,
          type: 'info',
          duration: 10000,
          showClose: true
        })
      }
    } else if (isFree === true && downloadUrl) {
      // 如果有下载链接但格式不正确
      ElMessage.info(`下载链接格式异常，请手动处理：${downloadUrl}`)
    } else if (isFree === false) {
      // 如果需要付费
      ElMessage.warning('该文件下载需要VIP会员或付费')
    } else {
      // 无法确定或没有下载链接
      ElMessage.info('无法获取有效的下载链接，请检查文件状态')
    }
    
  } catch (error) {
    console.error('下载API测试失败:', error)
    
    // 分析错误信息判断是否因为收费导致的失败
    let isFree = null
    const errorMessage = error.message?.toLowerCase() || ''
    
    if (errorMessage.includes('vip') || errorMessage.includes('premium') || 
        errorMessage.includes('会员') || errorMessage.includes('付费') ||
        errorMessage.includes('升级') || errorMessage.includes('订阅')) {
      isFree = false
    }
    
    file.downloadTestResult = {
      success: false,
      isFree: isFree,
      error: error.message,
      analysisDetails: [`测试失败: ${error.message}`]
    }
    
    ElMessage.error(`下载API测试失败：${error.message}`)
  } finally {
    file.testingDownload = false
  }
}

const uploadRef = ref()

// 解析文件夹路径，确定宠物名称和文件夹类型
const parseFolderPath = (folder) => {
  // 从当前文件列表的路径信息推断
  // 假设文件夹结构为: 宠物名称/子文件夹名称
  const folderName = folder.filename

  // 获取文件夹类型映射
  const folderTypeMap = {
    '相册图片': 'photos',
    '花费记录': 'expenses',
    '健康记录': 'health',
    '文档资料': 'documents',
    '事件记录': 'events'
  }

  const folderType = folderTypeMap[folderName]

  if (folderType) {
    // 这是一个子文件夹，需要找到对应的宠物名称
    // 从当前显示的文件列表中推断宠物名称
    // 这里需要根据实际的导航状态来确定
    const petName = getCurrentPetName()
    return { petName, folderType }
  }

  // 如果是宠物主文件夹，返回宠物名称和main类型
  return { petName: folderName, folderType: 'main' }
}

// 获取当前宠物名称（从导航状态推断）
const getCurrentPetName = () => {
  // 从当前文件列表中推断宠物名称
  // 如果当前在子文件夹中，需要找到父级宠物文件夹

  // 方法1: 从当前显示的文件列表路径推断
  if (listParentId.value && listParentId.value !== '0') {
    // 如果有父级ID，尝试从已知的宠物列表中匹配
    for (const pet of pets.value) {
      // 这里需要更复杂的逻辑来匹配文件夹ID和宠物名称
      // 暂时使用第一个宠物作为默认值
      if (pets.value.length > 0) {
        return pets.value[0].name
      }
    }
  }

  // 方法2: 如果只有一个宠物，直接返回
  if (pets.value.length === 1) {
    return pets.value[0].name
  }

  // 方法3: 从文件列表中的文件夹名称推断
  // 检查当前文件列表中是否有宠物主文件夹
  for (const file of fileList.value) {
    if (file.type === 1) { // 文件夹
      for (const pet of pets.value) {
        if (file.filename === pet.name) {
          return pet.name
        }
      }
    }
  }

  return null
}

// 直接上传文件（备用方案）
const uploadFilesDirectly = async () => {
  const targetFolderId = currentUploadFolder.value.fileID
  const folderName = currentUploadFolder.value.filename

  ElMessage.info(`开始上传 ${folderUploadFiles.value.length} 个文件到 "${folderName}" 文件夹`)

  let successCount = 0
  let failCount = 0
  const results = []

  for (let i = 0; i < folderUploadFiles.value.length; i++) {
    const fileItem = folderUploadFiles.value[i]
    const file = fileItem.raw

    try {
      console.log(`上传文件 ${i + 1}/${folderUploadFiles.value.length}: ${file.name}`)

      // 更新进度
      uploadProgress.value = Math.round(((i + 1) / folderUploadFiles.value.length) * 100)

      const result = await uploadFileWithRetry(file, targetFolderId)

      if (result.success) {
        successCount++
        results.push({
          fileName: file.name,
          status: 'success',
          fileId: result.data?.fileID
        })
        console.log(`文件 "${file.name}" 上传成功`)
      } else {
        failCount++
        results.push({
          fileName: file.name,
          status: 'failed',
          error: result.message
        })
        console.error(`文件 "${file.name}" 上传失败:`, result.message)
      }

      // 添加延迟避免频率限制
      if (i < folderUploadFiles.value.length - 1) {
        await delay(2000) // 增加延迟到2秒
      }

    } catch (error) {
      failCount++
      results.push({
        fileName: file.name,
        status: 'failed',
        error: error.message
      })
      console.error(`文件 "${file.name}" 上传异常:`, error)
    }
  }

  // 显示结果
  if (successCount > 0) {
    uploadStatus.value = 'success'
    ElMessage.success(`上传完成！成功: ${successCount}个，失败: ${failCount}个`)
  } else {
    uploadStatus.value = 'exception'
    ElMessage.error(`上传失败！失败: ${failCount}个`)
  }

  // 更新结果显示
  lastResult.value = {
    action: 'uploadToFolder',
    targetFolder: folderName,
    summary: `成功: ${successCount}个，失败: ${failCount}个`,
    details: results
  }
}

// 加载宠物目录结构
const loadPetDirectoryStructure = async () => {
  if (!petFileManager) {
    ElMessage.error('请先测试连接')
    return
  }

  loadingStructure.value = true
  try {
    // 获取宠物列表
    const petList = await petFileManager.getUserPets()
    if (petList.length === 0) {
      ElMessage.warning('没有找到宠物，请先添加宠物')
      petDirectoryStructure.value = []
      return
    }

    ElMessage.info(`开始获取 ${petList.length} 个宠物的目录结构...`)

    const structures = []

    for (let i = 0; i < petList.length; i++) {
      const pet = petList[i]
      try {
        console.log(`获取宠物 ${i + 1}/${petList.length}: ${pet.name} 的目录结构`)

        // 添加延迟避免频率限制
        if (i > 0) {
          await delay(1500)
        }

        // 获取宠物文件夹结构
        const structure = await petFileManager.getPetFolderStructure(pet.name)

        if (structure) {
          structures.push({
            petName: pet.name,
            mainFolder: structure.mainFolder,
            subFolders: structure.subFolders
          })
          console.log(`宠物 "${pet.name}" 目录结构获取成功:`, structure)
        } else {
          console.warn(`宠物 "${pet.name}" 的目录结构不存在`)
          structures.push({
            petName: pet.name,
            mainFolder: null,
            subFolders: {}
          })
        }

      } catch (error) {
        console.error(`获取宠物 "${pet.name}" 目录结构失败:`, error)
        structures.push({
          petName: pet.name,
          mainFolder: null,
          subFolders: {},
          error: error.message
        })
      }
    }

    petDirectoryStructure.value = structures

    if (structures.length > 0) {
      ElMessage.success(`目录结构获取完成！共获取 ${structures.length} 个宠物的信息`)
    } else {
      ElMessage.warning('未获取到任何宠物目录结构')
    }

  } catch (error) {
    console.error('获取宠物目录结构失败:', error)
    ElMessage.error(`获取目录结构失败: ${error.message}`)
    petDirectoryStructure.value = []
  } finally {
    loadingStructure.value = false
  }
}

// 存储迁移测试方法
const initializeMigrationTest = async () => {
  migrationTest.initializing = true
  try {
    // 重置状态
    Object.assign(migrationTest.status, {
      connected: false,
      petsLoaded: false
    })

    // 检查连接状态
    if (!client || !petFileManager) {
      ElMessage.error('请先测试连接')
      return
    }

    migrationTest.status.connected = true
    migrationTest.status.petsLoaded = pets.value.length > 0

    if (!migrationTest.status.petsLoaded) {
      ElMessage.warning('未找到宠物数据，请确保已添加宠物')
    } else {
      ElMessage.success('迁移测试初始化完成！可以开始CRUD测试')
    }

  } catch (error) {
    console.error('初始化迁移测试失败:', error)
    ElMessage.error(`初始化失败: ${error.message}`)
  } finally {
    migrationTest.initializing = false
  }
}

// Create 测试方法
const handleCreateTestFileSelect = (file) => {
  migrationTest.create.selectedFile = file.raw
}

const canTestCreate = () => {
  return migrationTest.create.selectedPet &&
         migrationTest.create.folderType &&
         migrationTest.create.selectedFile &&
         migrationTest.create.uploadAPI
}

const testCreateOperation = async () => {
  if (!client || !petFileManager) {
    ElMessage.error('请先初始化测试')
    return
  }

  migrationTest.create.loading = true
  migrationTest.create.result = null

  try {
    const pet = pets.value.find(p => p.id === migrationTest.create.selectedPet)
    if (!pet) {
      throw new Error('未找到选中的宠物')
    }

    console.log('开始Create测试:', {
      宠物: pet.name,
      文件夹类型: migrationTest.create.folderType,
      文件名: migrationTest.create.selectedFile.name,
      上传API: migrationTest.create.uploadAPI
    })

    // 获取目标文件夹ID
    const folderId = await petFileManager.getPetFolderID(pet.name, migrationTest.create.folderType)
    if (!folderId) {
      throw new Error(`未找到宠物 "${pet.name}" 的 "${migrationTest.create.folderType}" 文件夹`)
    }

    let result = null

    // 根据选择的API进行不同的上传测试
    switch (migrationTest.create.uploadAPI) {
      case 'v1':
        // 使用v1版本API
        result = await client.uploadFile(migrationTest.create.selectedFile, migrationTest.create.selectedFile.name, {
          parentFileID: folderId
        })
        break
      
      case 'v2':
        // 使用v2版本API
        result = await client.uploadFileV2(migrationTest.create.selectedFile, migrationTest.create.selectedFile.name, {
          parentFileID: folderId
        })
        break
      
      case 'image':
        // 使用图片专用API
        if (!migrationTest.create.selectedFile.type.startsWith('image/')) {
          throw new Error('图片专用API只能上传图片文件')
        }
        result = await client.uploadImage(migrationTest.create.selectedFile, {
          parentFileID: folderId
        })
        break
      
      default:
        throw new Error('未知的上传API类型')
    }

    migrationTest.create.result = {
      success: result.success,
      timestamp: new Date().toLocaleString(),
      data: result,
      operation: 'CREATE',
      apiType: migrationTest.create.uploadAPI
    }

    if (result.success) {
      ElMessage.success(`✅ Create测试通过！${migrationTest.create.uploadAPI}版本API文件上传功能正常${result.fallback ? '（使用v1版本备选）' : ''}`)
    } else {
      ElMessage.error(`❌ Create测试失败: ${result.message}`)
    }

  } catch (error) {
    console.error('Create测试失败:', error)
    migrationTest.create.result = {
      success: false,
      timestamp: new Date().toLocaleString(),
      data: { error: error.message },
      operation: 'CREATE',
      apiType: migrationTest.create.uploadAPI
    }
    ElMessage.error(`❌ Create测试失败: ${error.message}`)
  } finally {
    migrationTest.create.loading = false
  }
}

// Read 测试方法
const canTestRead = () => {
  const { readType, folderId, fileId, searchKeyword } = migrationTest.read
  
  switch (readType) {
    case 'list':
      return true // 文件列表不需要特殊验证
    case 'detail':
      return fileId && fileId.trim() !== ''
    case 'search':
      return searchKeyword && searchKeyword.trim() !== ''
    case 'stats':
      return folderId && folderId.trim() !== ''
    default:
      return false
  }
}

const testReadOperation = async () => {
  if (!client) {
    ElMessage.error('请先初始化测试')
    return
  }

  migrationTest.read.loading = true
  migrationTest.read.result = null

  try {
    console.log('开始Read测试:', {
      读取类型: migrationTest.read.readType,
      文件夹ID: migrationTest.read.folderId,
      文件ID: migrationTest.read.fileId,
      搜索关键词: migrationTest.read.searchKeyword,
      排序方式: migrationTest.read.orderBy,
      排序方向: migrationTest.read.orderDirection,
      每页数量: migrationTest.read.limit
    })

    let result = null

    // 根据读取类型进行不同的测试
    switch (migrationTest.read.readType) {
      case 'list':
        // 获取文件列表
        result = await client.listFiles('/', {
          parentFileID: parseInt(migrationTest.read.folderId) || 0,
          orderBy: migrationTest.read.orderBy,
          orderDirection: migrationTest.read.orderDirection,
          limit: migrationTest.read.limit
        })
        break
      
      case 'detail':
        // 获取文件详情
        if (!migrationTest.read.fileId) {
          throw new Error('请输入文件ID')
        }
        result = await client.getFileDetails(parseInt(migrationTest.read.fileId))
        break
      
      case 'search':
        // 搜索文件
        if (!migrationTest.read.searchKeyword) {
          throw new Error('请输入搜索关键词')
        }
        result = await client.searchFiles(migrationTest.read.searchKeyword, {
          parentFileID: parseInt(migrationTest.read.folderId) || 0,
          orderBy: migrationTest.read.orderBy,
          orderDirection: migrationTest.read.orderDirection,
          limit: migrationTest.read.limit
        })
        break
      
      case 'stats':
        // 获取文件夹统计信息
        if (!migrationTest.read.folderId) {
          throw new Error('请输入文件夹ID')
        }
        result = await client.getFolderStats(parseInt(migrationTest.read.folderId))
        break
      
      default:
        throw new Error('未知的读取类型')
    }

    migrationTest.read.result = {
      success: result.success,
      timestamp: new Date().toLocaleString(),
      data: result.data || result,
      operation: 'READ',
      readType: migrationTest.read.readType
    }

    if (result.success) {
      ElMessage.success(`✅ Read测试通过！${migrationTest.read.readType}功能正常`)
    } else {
      ElMessage.error(`❌ Read测试失败: ${result.message}`)
    }

  } catch (error) {
    console.error('Read测试失败:', error)
    migrationTest.read.result = {
      success: false,
      timestamp: new Date().toLocaleString(),
      data: { error: error.message },
      operation: 'READ',
      readType: migrationTest.read.readType
    }
    ElMessage.error(`❌ Read测试失败: ${error.message}`)
  } finally {
    migrationTest.read.loading = false
  }
}

// Delete 测试方法
const canTestDelete = () => {
  return migrationTest.delete.fileId
}

const testDeleteOperation = async () => {
  if (!client) {
    ElMessage.error('请先初始化测试')
    return
  }

  // 确认操作
  try {
    await ElMessageBox.confirm(
      '删除测试将永久删除指定文件，此操作不可逆。确定继续吗？',
      '确认Delete测试',
      {
        confirmButtonText: '确定删除',
        cancelButtonText: '取消',
        type: 'warning',
      }
    )
  } catch {
    return
  }

  migrationTest.delete.loading = true
  migrationTest.delete.result = null

  try {
    const fileId = parseInt(migrationTest.delete.fileId)
    console.log('开始Delete测试:', { 文件ID: fileId })

    // 先获取文件信息
    let fileName = '未知文件'
    try {
      const fileInfo = await client.getFileInfo(fileId)
      if (fileInfo.success && fileInfo.data) {
        fileName = fileInfo.data.filename || fileInfo.data.name || '未知文件'
      }
    } catch (error) {
      console.warn('获取文件信息失败，将使用默认文件名:', error.message)
      // 继续执行删除操作
    }

    // 执行删除
    const result = await client.deleteFile(fileId)

    migrationTest.delete.result = {
      success: result.success,
      timestamp: new Date().toLocaleString(),
      data: {
        ...result,
        deletedFile: { id: fileId, name: fileName }
      },
      operation: 'DELETE'
    }

    if (result.success) {
      ElMessage.success(`✅ Delete测试通过！文件 "${fileName}" 已删除`)
    } else {
      ElMessage.error(`❌ Delete测试失败: ${result.message}`)
    }

  } catch (error) {
    console.error('Delete测试失败:', error)
    migrationTest.delete.result = {
      success: false,
      timestamp: new Date().toLocaleString(),
      data: { error: error.message },
      operation: 'DELETE'
    }
    ElMessage.error(`❌ Delete测试失败: ${error.message}`)
  } finally {
    migrationTest.delete.loading = false
  }
}

// 测试状态辅助方法
const getTestStatusType = (testType) => {
  const testData = migrationTest[testType]
  if (!testData.result) return 'info'
  return testData.result.success ? 'success' : 'danger'
}

const getTestStatusText = (testType) => {
  const testData = migrationTest[testType]
  if (!testData.result) return '未测试'
  return testData.result.success ? '通过' : '失败'
}

const getMigrationProgressType = () => {
  const tests = ['create', 'read', 'delete']
  const completedTests = tests.filter(test => migrationTest[test].result)
  const successfulTests = tests.filter(test => migrationTest[test].result?.success)

  if (completedTests.length === 0) return 'info'
  if (successfulTests.length === tests.length) return 'success'
  if (successfulTests.length > 0) return 'warning'
  return 'danger'
}

const getMigrationProgressText = () => {
  const tests = ['create', 'read', 'delete']
  const completedTests = tests.filter(test => migrationTest[test].result)
  return `${completedTests.length}/3 已测试`
}

const getOverallAssessmentType = () => {
  const tests = ['create', 'read', 'delete']
  const completedTests = tests.filter(test => migrationTest[test].result)
  const successfulTests = tests.filter(test => migrationTest[test].result?.success)

  if (completedTests.length === 0) return 'info'

  const successRate = (successfulTests.length / completedTests.length) * 100
  if (successRate === 100) return 'success'
  if (successRate >= 75) return 'warning'
  return 'danger'
}

const getOverallAssessmentText = () => {
  const tests = ['create', 'read', 'delete']
  const completedTests = tests.filter(test => migrationTest[test].result)
  const successfulTests = tests.filter(test => migrationTest[test].result?.success)

  if (completedTests.length === 0) {
    return '请完成CRUD测试以获得评估结果'
  }

  const successRate = (successfulTests.length / completedTests.length) * 100

  if (successRate === 100) {
    return '✅ 完全可行 - 123云盘可以完全替代Supabase'
  } else if (successRate >= 75) {
    return '⚠️ 基本可行 - 大部分功能正常，需注意部分限制'
  } else if (successRate >= 50) {
    return '⚠️ 部分可行 - 存在问题，需要额外解决方案'
  } else {
    return '❌ 不建议迁移 - 存在重大问题'
  }
}

const getMigrationRecommendations = () => {
  const recommendations = []
  const tests = ['create', 'read', 'delete']
  const completedTests = tests.filter(test => migrationTest[test].result)

  if (completedTests.length === 0) {
    return ['请先完成所有CRUD测试以获得准确的评估']
  }

  // 基于测试结果给出建议
  if (migrationTest.create.result?.success) {
    recommendations.push('✅ 文件上传功能正常，支持创建操作')
  } else if (migrationTest.create.result) {
    recommendations.push('❌ 文件上传存在问题，需要优化创建流程')
  }

  if (migrationTest.read.result?.success) {
    recommendations.push('✅ 文件读取功能正常，支持列表和内容获取')
  } else if (migrationTest.read.result) {
    recommendations.push('❌ 文件读取存在问题，需要检查API权限')
  }

  if (migrationTest.delete.result?.success) {
    recommendations.push('✅ 文件删除功能正常')
  } else if (migrationTest.delete.result) {
    recommendations.push('❌ 文件删除存在问题，需要检查权限设置')
  }

  // 通用建议
  recommendations.push('💡 建议实施渐进式迁移，先迁移非关键数据')
  recommendations.push('💡 建议保留Supabase作为备份，确保数据安全')
  recommendations.push('💡 建议实现API频率限制处理和重试机制')

  return recommendations
}

// ==================== 滨纷云S3相关方法 ====================

// 滨纷云S3客户端实例
let binfenClient = null

/**
 * 测试滨纷云连接
 */
const testBinfenConnection = async () => {
  if (!binfenConfig.accessKeyId || !binfenConfig.secretAccessKey || !binfenConfig.endpoint) {
    ElMessage.error('请先在设置页面配置滨纷云S3的API信息')
    return
  }

  binfenTesting.value = true
  binfenConnectionResult.value = null

  try {
    // 动态导入AWS SDK（需要先安装）
    const { BinfenS3Client } = await import('@/services/storage/BinfenS3Client.js')
    
    binfenClient = new BinfenS3Client(binfenConfig)
    const result = await binfenClient.testConnection()
    
    binfenConnectionResult.value = result
    binfenLastResult.value = result

    if (result.success) {
      ElMessage.success('滨纷云S3连接测试成功！')
      // 自动加载存储桶列表
      await listBinfenBuckets()
    } else {
      ElMessage.error(`连接测试失败：${result.message}`)
    }
  } catch (error) {
    const errorMsg = error.message || '连接测试失败'
    binfenConnectionResult.value = { success: false, message: errorMsg }
    binfenLastResult.value = { error: errorMsg }
    ElMessage.error(`连接测试失败：${errorMsg}`)
    console.error('滨纷云连接测试错误:', error)
  } finally {
    binfenTesting.value = false
  }
}

/**
 * 列出存储桶
 */
const listBinfenBuckets = async () => {
  if (!binfenClient) {
    ElMessage.error('请先测试连接')
    return
  }

  binfenLoading.value = true
  try {
    const result = await binfenClient.listBuckets()
    if (result.success) {
      binfenBuckets.value = result.buckets
      binfenLastResult.value = result
      ElMessage.success(`获取到 ${result.buckets.length} 个存储桶`)
    } else {
      ElMessage.error(`获取存储桶失败：${result.error}`)
      binfenLastResult.value = result
    }
  } catch (error) {
    ElMessage.error(`获取存储桶失败：${error.message}`)
    binfenLastResult.value = { error: error.message }
  } finally {
    binfenLoading.value = false
  }
}

/**
 * 选择存储桶
 */
const selectBinfenBucket = async (bucketName) => {
  binfenConfig.bucket = bucketName
  ElMessage.success(`已选择存储桶：${bucketName}`)
  
  // 自动加载对象列表
  await listBinfenObjects()
}

/**
 * 获取存储桶信息
 */
const getBinfenBucketInfo = async (bucketName) => {
  if (!binfenClient) {
    ElMessage.error('请先测试连接')
    return
  }

  binfenLoading.value = true
  try {
    const result = await binfenClient.getBucketInfo(bucketName)
    binfenLastResult.value = result
    
    if (result.success) {
      ElMessage.success(result.message)
    } else {
      ElMessage.error(`获取存储桶信息失败：${result.error}`)
    }
  } catch (error) {
    ElMessage.error(`获取存储桶信息失败：${error.message}`)
    binfenLastResult.value = { error: error.message }
  } finally {
    binfenLoading.value = false
  }
}

/**
 * 列出对象
 */
const listBinfenObjects = async () => {
  if (!binfenClient || !binfenConfig.bucket) {
    ElMessage.error('请先选择存储桶')
    return
  }

  binfenLoading.value = true
  try {
    const result = await binfenClient.listObjects(binfenConfig.bucket, binfenCurrentPath.value)
    if (result.success) {
      binfenObjects.value = result.objects
      binfenLastResult.value = result
      ElMessage.success(`获取到 ${result.objects.length} 个对象`)
    } else {
      ElMessage.error(`获取对象列表失败：${result.error}`)
      binfenLastResult.value = result
    }
  } catch (error) {
    ElMessage.error(`获取对象列表失败：${error.message}`)
    binfenLastResult.value = { error: error.message }
  } finally {
    binfenLoading.value = false
  }
}

/**
 * 进入文件夹
 */
const enterBinfenFolder = async (folderKey) => {
  binfenCurrentPath.value = folderKey
  await listBinfenObjects()
}

/**
 * 触发文件上传
 */
const triggerBinfenUpload = () => {
  if (!binfenConfig.bucket) {
    ElMessage.error('请先选择存储桶')
    return
  }
  binfenUploadRef.value?.clearFiles()
  binfenUploadRef.value?.$el.querySelector('input').click()
}

/**
 * 处理文件选择
 */
const handleBinfenFileSelect = async (file) => {
  if (!binfenClient || !binfenConfig.bucket) {
    ElMessage.error('请先选择存储桶')
    return
  }

  binfenUploading.value = true
  try {
    // 构建文件key
    const fileName = file.name
    const fileKey = binfenCurrentPath.value + fileName
    
    const result = await binfenClient.uploadFile(binfenConfig.bucket, fileKey, file.raw)
    
    if (result.success) {
      ElMessage.success('文件上传成功')
      binfenLastResult.value = result
      // 刷新对象列表
      await listBinfenObjects()
    } else {
      ElMessage.error(`文件上传失败：${result.error}`)
      binfenLastResult.value = result
    }
  } catch (error) {
    ElMessage.error(`文件上传失败：${error.message}`)
    binfenLastResult.value = { error: error.message }
  } finally {
    binfenUploading.value = false
  }
}

/**
 * 下载对象
 */
const downloadBinfenObject = async (objectKey) => {
  if (!binfenClient || !binfenConfig.bucket) {
    ElMessage.error('请先选择存储桶')
    return
  }

  try {
    const result = await binfenClient.downloadFile(binfenConfig.bucket, objectKey)
    
    if (result.success) {
      // 在新窗口打开下载链接
      window.open(result.downloadUrl, '_blank')
      ElMessage.success('下载链接已生成')
      binfenLastResult.value = result
    } else {
      ElMessage.error(`生成下载链接失败：${result.error}`)
      binfenLastResult.value = result
    }
  } catch (error) {
    ElMessage.error(`下载失败：${error.message}`)
    binfenLastResult.value = { error: error.message }
  }
}

/**
 * 删除对象
 */
const deleteBinfenObject = async (objectKey) => {
  if (!binfenClient || !binfenConfig.bucket) {
    ElMessage.error('请先选择存储桶')
    return
  }

  try {
    await ElMessageBox.confirm(
      `确定要删除对象 "${objectKey}" 吗？此操作不可恢复。`,
      '确认删除',
      {
        confirmButtonText: '确定',
        cancelButtonText: '取消',
        type: 'warning'
      }
    )

    const result = await binfenClient.deleteObject(binfenConfig.bucket, objectKey)
    
    if (result.success) {
      ElMessage.success('删除成功')
      binfenLastResult.value = result
      // 刷新对象列表
      await listBinfenObjects()
    } else {
      ElMessage.error(`删除失败：${result.error}`)
      binfenLastResult.value = result
    }
  } catch (error) {
    if (error !== 'cancel') {
      ElMessage.error(`删除失败：${error.message}`)
      binfenLastResult.value = { error: error.message }
    }
  }
}

/**
 * 检查滨纷云文件是否可预览
 */
const isBinfenPreviewable = (fileName) => {
  return isPreviewableFile(fileName)
}

/**
 * 预览滨纷云文件
 */
const previewBinfenFile = async (objectKey) => {
  if (!binfenClient || !binfenConfig.bucket) {
    ElMessage.error('请先选择存储桶')
    return
  }

  previewLoading.value = true
  binfenPreviewFileName.value = objectKey
  
  try {
    // 生成预览URL
    const result = await binfenClient.downloadFile(binfenConfig.bucket, objectKey)
    
    if (result.success) {
      binfenPreviewUrl.value = result.downloadUrl
      
      // 判断文件类型
      if (safeIsImageFile(objectKey)) {
        binfenPreviewFileType.value = 'image'
      } else if (safeIsVideoFile(objectKey)) {
        binfenPreviewFileType.value = 'video'
      } else {
        binfenPreviewFileType.value = 'unknown'
      }
      
      binfenPreviewVisible.value = true
      binfenLastResult.value = result
    } else {
      ElMessage.error(`生成预览链接失败：${result.error}`)
      binfenLastResult.value = result
    }
  } catch (error) {
    ElMessage.error(`预览失败：${error.message}`)
    binfenLastResult.value = { error: error.message }
  } finally {
    previewLoading.value = false
  }
}

/**
 * 处理预览错误
 */
const handlePreviewError = () => {
  ElMessage.error('文件预览失败，可能是文件格式不支持或网络问题')
}

</script>

<style scoped>
.cloud-pan-test {
  padding: 20px;
  max-width: 1200px;
  margin: 0 auto;
}

.page-header {
  text-align: center;
  margin-bottom: 30px;
}

.page-header h1 {
  color: #409EFF;
  margin-bottom: 10px;
}

.page-header p {
  color: #666;
  font-size: 16px;
}

.config-card {
  margin-bottom: 20px;
}

.card-header {
  display: flex;
  justify-content: space-between;
  align-items: center;
}

.header-actions {
  display: flex;
  gap: 10px;
}

.config-display {
  padding: 20px 0;
}

.config-item {
  display: flex;
  align-items: center;
  margin-bottom: 12px;
}

.config-item label {
  font-weight: 500;
  color: #606266;
  margin-right: 8px;
  min-width: 100px;
}

.config-item span {
  color: #303133;
}

.connection-result {
  margin-top: 20px;
}

.test-sections {
  display: grid;
  gap: 20px;
}

.test-card {
  margin-bottom: 20px;
}

.test-section h4 {
  margin-bottom: 15px;
  color: #333;
}

.test-row {
  margin-bottom: 15px;
  align-items: center;
}

.upload-controls {
  margin-top: 20px;
}

.upload-progress {
  margin-top: 15px;
}

.result-card {
  margin-top: 20px;
}

.result-content {
  background: #f5f5f5;
  padding: 15px;
  border-radius: 4px;
  font-family: 'Courier New', monospace;
  font-size: 12px;
  max-height: 400px;
  overflow-y: auto;
}

.el-upload {
  width: 100%;
}

.el-upload__dragger {
  width: 100%;
}

/* 文件夹预览样式 */
.folder-contents {
  margin-top: 16px;
}

.folder-path {
  margin-bottom: 12px;
  padding: 8px 12px;
  background-color: #f5f7fa;
  border-radius: 4px;
}

.folder-path .el-breadcrumb {
  font-size: 14px;
}

.folder-path .el-breadcrumb__item {
  cursor: pointer;
}

.folder-path .el-breadcrumb__item:hover {
  color: #409eff;
}

.file-item {
  display: flex;
  align-items: center;
  gap: 8px;
}

.folder-icon {
  color: #e6a23c;
  font-size: 16px;
}

.file-icon {
  color: #909399;
  font-size: 16px;
}

.file-name {
  flex: 1;
}

.file-name.clickable {
  color: #409eff;
  cursor: pointer;
}

.file-name.clickable:hover {
  text-decoration: underline;
}

/* 头部操作按钮样式 */
.header-actions {
  display: flex;
  gap: 8px;
  align-items: center;
}

.header-buttons {
  display: flex;
  gap: 10px;
  align-items: center;
}

/* 宠物目录结构样式 */
.structure-card {
  margin-bottom: 20px;
}

.empty-state {
  text-align: center;
  padding: 40px 20px;
}

.pet-structure {
  padding: 16px;
}

.folder-item {
  margin-bottom: 12px;
  padding: 12px;
  border-radius: 8px;
  border: 1px solid #e4e7ed;
}

.main-folder {
  background-color: #f0f9ff;
  border-color: #409eff;
}

.sub-folder {
  background-color: #f6ffed;
  border-color: #52c41a;
  margin-left: 20px;
}

.folder-info {
  display: flex;
  align-items: center;
  gap: 12px;
}

.folder-icon {
  font-size: 18px;
}

.folder-name {
  font-weight: 500;
  color: #303133;
  flex: 1;
}

.sub-folders {
  margin-top: 8px;
}

.no-subfolders {
  margin-top: 12px;
  padding: 12px;
  background-color: #fafafa;
  border-radius: 6px;
  border: 1px dashed #d9d9d9;
}

/* 存储迁移测试样式 */
.migration-test-card {
  margin-bottom: 20px;
}

.migration-status .status-item {
  display: flex;
  align-items: center;
  gap: 8px;
  margin-bottom: 8px;
}

.status-label {
  font-weight: 500;
  color: #606266;
  min-width: 80px;
}

.crud-tests {
  margin-top: 20px;
}

.test-card {
  height: 100%;
}

.test-header {
  display: flex;
  justify-content: space-between;
  align-items: center;
}

.test-content {
  padding: 16px 0;
}

.selected-file {
  margin-top: 8px;
  padding: 4px 8px;
  background-color: #f0f9ff;
  border-radius: 4px;
  font-size: 12px;
  color: #1890ff;
}

.test-result {
  margin-top: 15px;
  padding: 12px;
  background-color: #fafafa;
  border-radius: 6px;
}

.result-time {
  font-size: 12px;
  color: #909399;
  margin-left: 8px;
}

.result-details {
  margin-top: 10px;
}

.result-details pre {
  background: #f5f5f5;
  padding: 8px;
  border-radius: 4px;
  font-size: 11px;
  max-height: 150px;
  overflow-y: auto;
}

.file-list {
  margin-top: 10px;
}

.test-summary .summary-item {
  text-align: center;
  padding: 12px;
  border: 1px solid #e4e7ed;
  border-radius: 6px;
  background-color: #fafafa;
}

.summary-label {
  font-weight: 500;
  color: #606266;
  margin-bottom: 8px;
}

.overall-assessment {
  text-align: center;
  padding: 20px;
  background-color: #f8f9fa;
  border-radius: 8px;
}

.assessment-result {
  margin: 15px 0;
}

.recommendations {
  text-align: left;
  max-width: 600px;
  margin: 0 auto;
}

.recommendations ul {
  padding-left: 20px;
}

.recommendations li {
  margin-bottom: 8px;
  line-height: 1.5;
}

/* CRUD测试卡片颜色区分 */
.create-card .el-card__header {
  background-color: #f0f9ff;
}

.read-card .el-card__header {
  background-color: #f6ffed;
}

.delete-card .el-card__header {
  background-color: #fff1f0;
}

.file-list-display {
  margin-top: 15px;
}

.file-detail-display {
  margin-top: 15px;
}

.folder-stats-display {
  margin-top: 15px;
}

/* 测试面板区域样式 */
.test-panels-section {
  margin-top: 20px;
}

/* 整合后的测试面板样式 */
.integrated-test-panels {
  padding: 20px 0;
}

.integration-notice {
  margin-bottom: 30px;
}

.integration-notice .el-alert {
  border-radius: 8px;
}

.integration-notice ul {
  margin: 10px 0 0 0;
  padding-left: 20px;
}

.integration-notice li {
  margin-bottom: 8px;
  line-height: 1.6;
}

.core-function-section,
.storage-management-section,
.maintenance-tools-section {
  margin-bottom: 30px;
}

.section-title {
  margin: 0 0 20px 0;
  color: #303133;
  font-size: 18px;
  font-weight: 600;
  padding: 12px 16px;
  background: linear-gradient(135deg, #409eff 0%, #67c23a 100%);
  background-clip: text;
  -webkit-background-clip: text;
  -webkit-text-fill-color: transparent;
  border-left: 4px solid #409eff;
  padding-left: 16px;
}

.panel-item {
  padding: 20px;
  border: 1px solid #e4e7ed;
  border-radius: 8px;
  background-color: #fafbfc;
  transition: all 0.3s ease;
  height: 100%;
}

.panel-item:hover {
  border-color: #409eff;
  box-shadow: 0 4px 12px rgba(64, 158, 255, 0.15);
  transform: translateY(-2px);
}

.panel-item h4 {
  margin: 0 0 16px 0;
  color: #303133;
  font-size: 16px;
  font-weight: 600;
  border-bottom: 2px solid #e4e7ed;
  padding-bottom: 8px;
}

.panel-item h4:hover {
  color: #409eff;
}

/* 旧版网格布局样式保留（兼容性） */
.test-panels-grid {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(400px, 1fr));
  gap: 20px;
  padding: 20px 0;
}

.panel-item h3 {
  margin: 0 0 16px 0;
  color: #303133;
  font-size: 16px;
  font-weight: 600;
  border-bottom: 2px solid #e4e7ed;
  padding-bottom: 8px;
}

.panel-item h3:hover {
  color: #409eff;
}

/* 响应式设计 */
@media (max-width: 768px) {
  .test-panels-grid {
    grid-template-columns: 1fr;
    gap: 16px;
  }
  
  .panel-item {
    padding: 16px;
  }
  
  .maintenance-tools-section .el-col {
    margin-bottom: 20px;
  }
  
  .section-title {
    font-size: 16px;
  }
}
</style>
