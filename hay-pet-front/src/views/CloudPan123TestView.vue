<template>
  <div class="cloud-pan-test">
    <!-- 页面标题 -->
    <div class="page-header">
      <h1>☁️ 123云盘API测试</h1>
      <p>测试123云盘官方API的各项功能</p>
    </div>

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



      <!-- 文件上传 -->
      <el-card class="test-card" shadow="hover">
        <template #header>
          <span>📤 文件上传</span>
        </template>
        
        <div class="test-section">
          <el-upload
            ref="uploadRef"
            :auto-upload="false"
            :on-change="handleFileSelect"
            :show-file-list="true"
            drag
          >
            <el-icon class="el-icon--upload"><upload-filled /></el-icon>
            <div class="el-upload__text">
              将文件拖到此处，或<em>点击上传</em>
            </div>
          </el-upload>
          
          <div v-if="selectedFile" class="upload-controls">
            <el-row :gutter="10" class="test-row">
              <el-col :span="8">
                <el-input v-model="uploadParentId" placeholder="上传到文件夹ID (可选)" />
              </el-col>
              <el-col :span="8">
                <el-button type="primary" @click="uploadFile" :loading="uploading">
                  开始上传
                </el-button>
              </el-col>
            </el-row>
            
            <!-- 上传进度 -->
            <div v-if="uploadProgress > 0" class="upload-progress">
              <el-progress :percentage="uploadProgress" :status="uploadStatus" />
            </div>
          </div>
        </div>
      </el-card>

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

          <!-- 文件列表表格 -->
          <el-table :data="fileList" style="width: 100%; margin-top: 20px;" v-loading="loading">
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
            <el-table-column prop="size" label="大小" width="100">
              <template #default="scope">
                {{ scope.row.type === 0 ? formatFileSize(scope.row.size) : '-' }}
              </template>
            </el-table-column>
            <el-table-column prop="createTime" label="创建时间" width="180" />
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

      <!-- 直链功能测试 -->
      <el-card class="test-card" shadow="hover">
        <template #header>
          <span>🔗 直链功能</span>
        </template>

        <div class="test-section">
          <h4>直链空间管理</h4>
          <el-row :gutter="10" class="test-row">
            <el-col :span="8">
              <el-input v-model="directLinkFolderId" placeholder="文件夹ID" />
            </el-col>
            <el-col :span="4">
              <el-button @click="enableDirectLink" :loading="directLinkLoading">
                启用直链
              </el-button>
            </el-col>
            <el-col :span="4">
              <el-button @click="disableDirectLink" :loading="directLinkLoading">
                禁用直链
              </el-button>
            </el-col>
            <el-col :span="4">
              <el-button @click="checkDirectLinkStatus" :loading="directLinkLoading">
                检查状态
              </el-button>
            </el-col>
            <el-col :span="4">
              <el-button @click="getDirectLinkUrl" :loading="directLinkLoading">
                获取直链
              </el-button>
            </el-col>
          </el-row>
        </div>
      </el-card>
    </div>

    <!-- 宠物目录结构显示 -->
    <el-card class="structure-card" shadow="hover" style="margin-top: 20px;">
      <template #header>
        <div class="card-header">
          <span>📁 宠物目录结构</span>
          <el-button
            type="primary"
            @click="loadPetDirectoryStructure"
            :loading="loadingStructure"
            size="small"
          >
            获取目录结构
          </el-button>
        </div>
      </template>

      <div v-if="petDirectoryStructure.length === 0 && !loadingStructure" class="empty-state">
        <p style="text-align: center; color: #909399; margin: 40px 0;">
          点击"获取目录结构"按钮来加载宠物文件夹信息
        </p>
      </div>

      <div v-else>
        <el-collapse v-model="activeStructureNames" accordion>
          <el-collapse-item
            v-for="pet in petDirectoryStructure"
            :key="pet.petName"
            :title="`🐾 ${pet.petName}`"
            :name="pet.petName"
          >
            <div class="pet-structure">
              <!-- 主文件夹 -->
              <div class="folder-item main-folder">
                <div class="folder-info">
                  <span class="folder-icon">📁</span>
                  <span class="folder-name">{{ pet.petName }} (主文件夹)</span>
                  <el-tag size="small" type="primary">ID: {{ pet.mainFolder.id }}</el-tag>
                </div>
              </div>

              <!-- 子文件夹 -->
              <div v-if="Object.keys(pet.subFolders).length > 0" class="sub-folders">
                <div
                  v-for="(folder, folderType) in pet.subFolders"
                  :key="folderType"
                  class="folder-item sub-folder"
                >
                  <div class="folder-info">
                    <span class="folder-icon">📂</span>
                    <span class="folder-name">{{ folder.displayName }}</span>
                    <el-tag size="small" type="success">ID: {{ folder.id }}</el-tag>
                    <el-tag size="small" type="info">类型: {{ folderType }}</el-tag>
                  </div>
                </div>
              </div>

              <!-- 如果没有子文件夹 -->
              <div v-else class="no-subfolders">
                <p style="color: #909399; font-style: italic; margin-left: 20px;">
                  暂无子文件夹，可能需要先初始化宠物存储结构
                </p>
              </div>
            </div>
          </el-collapse-item>
        </el-collapse>
      </div>
    </el-card>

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
                  <el-form-item label="宠物:">
                    <el-select v-model="migrationTest.read.selectedPet" placeholder="选择宠物" style="width: 100%">
                      <el-option
                        v-for="pet in pets"
                        :key="pet.id"
                        :label="pet.name"
                        :value="pet.id"
                      />
                    </el-select>
                  </el-form-item>
                  <el-form-item label="文件夹:">
                    <el-select v-model="migrationTest.read.folderType" placeholder="选择文件夹" style="width: 100%">
                      <el-option label="相册图片" value="photos" />
                      <el-option label="花费记录" value="expenses" />
                      <el-option label="健康记录" value="health" />
                      <el-option label="文档资料" value="documents" />
                      <el-option label="事件记录" value="events" />
                    </el-select>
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

                  <div v-if="migrationTest.read.result.success && migrationTest.read.result.fileList" class="file-list">
                    <p><strong>文件列表 ({{ migrationTest.read.result.fileList.length }}个):</strong></p>
                    <el-table :data="migrationTest.read.result.fileList.slice(0, 3)" size="small" style="margin-top: 10px;">
                      <el-table-column prop="filename" label="文件名" />
                      <el-table-column prop="size" label="大小" width="80">
                        <template #default="scope">
                          {{ formatFileSize(scope.row.size) }}
                        </template>
                      </el-table-column>
                    </el-table>
                  </div>

                  <div class="result-details">
                    <el-collapse>
                      <el-collapse-item title="查看详情" name="1">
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
          <!-- Update 测试 -->
          <el-col :span="12">
            <el-card class="test-card update-card" shadow="hover">
              <template #header>
                <div class="test-header">
                  <span>🔄 Update - 更新文件测试</span>
                  <el-tag :type="getTestStatusType('update')" size="small">
                    {{ getTestStatusText('update') }}
                  </el-tag>
                </div>
              </template>

              <div class="test-content">
                <el-alert
                  title="策略：删除旧文件 + 上传新文件"
                  type="warning"
                  :closable="false"
                  style="margin-bottom: 15px;"
                />

                <el-form :model="migrationTest.update" label-width="80px" size="small">
                  <el-form-item label="文件ID:">
                    <el-input
                      v-model="migrationTest.update.targetFileId"
                      placeholder="输入要替换的文件ID"
                      style="width: 100%"
                    />
                  </el-form-item>
                  <el-form-item label="新文件:">
                    <el-upload
                      ref="updateTestUploadRef"
                      :auto-upload="false"
                      :on-change="handleUpdateTestFileSelect"
                      :show-file-list="false"
                      accept="*/*"
                    >
                      <el-button size="small" type="primary">选择新文件</el-button>
                    </el-upload>
                    <div v-if="migrationTest.update.selectedFile" class="selected-file">
                      {{ migrationTest.update.selectedFile.name }}
                    </div>
                  </el-form-item>
                </el-form>

                <el-button
                  type="warning"
                  @click="testUpdateOperation"
                  :loading="migrationTest.update.loading"
                  :disabled="!canTestUpdate()"
                  style="width: 100%; margin-bottom: 10px;"
                >
                  {{ migrationTest.update.loading ? '测试中...' : '测试更新' }}
                </el-button>

                <div v-if="migrationTest.update.result" class="test-result">
                  <el-tag :type="migrationTest.update.result.success ? 'success' : 'danger'" size="small">
                    {{ migrationTest.update.result.success ? '✅ 成功' : '❌ 失败' }}
                  </el-tag>
                  <span class="result-time">{{ migrationTest.update.result.timestamp }}</span>
                  <div class="result-details">
                    <el-collapse>
                      <el-collapse-item title="查看详情" name="1">
                        <pre>{{ JSON.stringify(migrationTest.update.result.data, null, 2) }}</pre>
                      </el-collapse-item>
                    </el-collapse>
                  </div>
                </div>
              </div>
            </el-card>
          </el-col>

          <!-- Delete 测试 -->
          <el-col :span="12">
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
                  <div class="summary-label">Update</div>
                  <el-tag :type="getTestStatusType('update')">
                    {{ getTestStatusText('update') }}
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

    <!-- 操作结果显示 -->
    <el-card v-if="lastResult" class="result-card" shadow="hover">
      <template #header>
        <span>📊 操作结果</span>
      </template>
      <pre class="result-content">{{ JSON.stringify(lastResult, null, 2) }}</pre>
    </el-card>
  </div>
</template>

<script setup>
import { ref, reactive, onMounted } from 'vue'
import { ElMessage, ElMessageBox } from 'element-plus'
import { UploadFilled, Folder, Document } from '@element-plus/icons-vue'
import { CloudPan123Client } from '@/services/storage/CloudPan123Client.js'
import { PetFileManager } from '@/services/storage/PetFileManager.js'
import { globalSettings, saveSettings, loadSettings } from '@/utils/settings.js'
import { supabase } from '@/utils/supabase.js'

// 响应式数据
const config = reactive({
  clientId: '',
  clientSecret: '',
  baseUrl: 'https://open-api.123pan.com',
  basePath: ''
})

const testing = ref(false)
const connectionResult = ref(null)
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



// 宠物数据
const pets = ref([])
const petFolderStructure = [
  '体重记录',
  '花费记录',
  '健康记录',
  '文档资料'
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
    result: null
  },
  read: {
    selectedPet: '',
    folderType: '',
    loading: false,
    result: null
  },
  update: {
    targetFileId: '',
    selectedFile: null,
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

    console.log('配置已更新:', config)
  } else {
    console.log('未找到123云盘配置')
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
  if (!bytes || bytes === 0) return '0 B'
  const k = 1024
  const sizes = ['B', 'KB', 'MB', 'GB']
  const i = Math.floor(Math.log(bytes) / Math.log(k))
  return parseFloat((bytes / Math.pow(k, i)).toFixed(2)) + ' ' + sizes[i]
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

// 上传文件
const uploadFile = async () => {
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
    
    ElMessage.success('文件上传成功！')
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
    ElMessage.error(`上传失败：${error.message}`)
  } finally {
    uploading.value = false
  }
}

// 加载文件列表
const loadFileList = async (retryCount = 0) => {
  if (!client) {
    ElMessage.error('请先测试连接')
    return
  }

  loading.value = true
  try {
    // 优先使用输入的文件夹ID，否则使用配置中的basePath，最后才是根目录
    let parentId = 0
    if (listParentId.value) {
      parentId = parseInt(listParentId.value)
    } else if (config.basePath) {
      parentId = parseInt(config.basePath)
    }

    console.log('当前配置的basePath:', config.basePath)
    console.log('使用的parentFileID:', parentId)

    const result = await client.listFiles('/', { parentFileID: parentId, limit: 100 })
    lastResult.value = result

    if (result.success) {
      fileList.value = result.data.fileList || []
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
        loadFileList(retryCount + 1)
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
  listParentId.value = folder.fileId || folder.fileID || folder.id
  loadFileList()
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
          results.push({
            petName: pet.name,
            status: 'created',
            message: '文件夹创建成功',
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

        // 创建宠物主文件夹
        console.log(`创建宠物 "${pet.name}" 的主文件夹...`)
        const mainFolderResult = await client.createFolder(pet.name)
        if (!mainFolderResult.success) {
          throw new Error(`创建主文件夹失败: ${mainFolderResult.message}`)
        }

        const mainFolderId = mainFolderResult.data.dirID
        console.log(`宠物 "${pet.name}" 主文件夹创建成功，ID: ${mainFolderId}`)

        // 等待一下再创建子文件夹
        await delay(1000)

        // 创建子文件夹
        const subFolderResults = []
        for (let j = 0; j < petFolderStructure.length; j++) {
          const subFolderName = petFolderStructure[j]
          try {
            console.log(`创建子文件夹: ${subFolderName}`)

            // 子文件夹之间也要有延迟
            if (j > 0) {
              await delay(800)
            }

            const subFolderResult = await client.createFolder(subFolderName, mainFolderId)
            if (subFolderResult.success) {
              subFolderResults.push({
                name: subFolderName,
                id: subFolderResult.data.dirID,
                success: true
              })
              console.log(`子文件夹 "${subFolderName}" 创建成功`)
            } else {
              subFolderResults.push({
                name: subFolderName,
                success: false,
                error: subFolderResult.message
              })
              console.warn(`子文件夹 "${subFolderName}" 创建失败: ${subFolderResult.message}`)
            }
          } catch (error) {
            subFolderResults.push({
              name: subFolderName,
              success: false,
              error: error.message
            })
            console.error(`子文件夹 "${subFolderName}" 创建异常:`, error)
          }
        }

        createdCount++
        results.push({
          petName: pet.name,
          status: 'created',
          mainFolderId: mainFolderId,
          subFolders: subFolderResults
        })

        console.log(`宠物 "${pet.name}" 文件夹结构创建完成`)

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
         migrationTest.create.selectedFile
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
      文件名: migrationTest.create.selectedFile.name
    })

    // 获取目标文件夹ID
    const folderId = await petFileManager.getPetFolderID(pet.name, migrationTest.create.folderType)
    if (!folderId) {
      throw new Error(`未找到宠物 "${pet.name}" 的 "${migrationTest.create.folderType}" 文件夹`)
    }

    // 使用PetFileManager的上传方法
    const result = await petFileManager.uploadFileToPetFolder(
      pet.name,
      migrationTest.create.folderType,
      migrationTest.create.selectedFile
    )

    migrationTest.create.result = {
      success: result.success,
      timestamp: new Date().toLocaleString(),
      data: result,
      operation: 'CREATE'
    }

    if (result.success) {
      ElMessage.success('✅ Create测试通过！文件上传功能正常')
    } else {
      ElMessage.error(`❌ Create测试失败: ${result.message}`)
    }

  } catch (error) {
    console.error('Create测试失败:', error)
    migrationTest.create.result = {
      success: false,
      timestamp: new Date().toLocaleString(),
      data: { error: error.message },
      operation: 'CREATE'
    }
    ElMessage.error(`❌ Create测试失败: ${error.message}`)
  } finally {
    migrationTest.create.loading = false
  }
}

// Read 测试方法
const canTestRead = () => {
  return migrationTest.read.selectedPet && migrationTest.read.folderType
}

const testReadOperation = async () => {
  if (!petFileManager) {
    ElMessage.error('请先初始化测试')
    return
  }

  migrationTest.read.loading = true
  migrationTest.read.result = null

  try {
    const pet = pets.value.find(p => p.id === migrationTest.read.selectedPet)
    if (!pet) {
      throw new Error('未找到选中的宠物')
    }

    console.log('开始Read测试:', {
      宠物: pet.name,
      文件夹类型: migrationTest.read.folderType
    })

    // 获取文件夹ID
    const folderId = await petFileManager.getPetFolderID(pet.name, migrationTest.read.folderType)
    if (!folderId) {
      throw new Error(`未找到宠物 "${pet.name}" 的 "${migrationTest.read.folderType}" 文件夹`)
    }

    // 获取文件列表
    const result = await client.listFiles('/', { parentFileID: folderId, limit: 100 })

    migrationTest.read.result = {
      success: result.success,
      timestamp: new Date().toLocaleString(),
      data: result,
      fileList: result.success ? result.data.fileList : [],
      operation: 'READ'
    }

    if (result.success) {
      ElMessage.success(`✅ Read测试通过！成功获取 ${result.data.fileList.length} 个文件`)
    } else {
      ElMessage.error(`❌ Read测试失败: ${result.message}`)
    }

  } catch (error) {
    console.error('Read测试失败:', error)
    migrationTest.read.result = {
      success: false,
      timestamp: new Date().toLocaleString(),
      data: { error: error.message },
      fileList: [],
      operation: 'READ'
    }
    ElMessage.error(`❌ Read测试失败: ${error.message}`)
  } finally {
    migrationTest.read.loading = false
  }
}

// Update 测试方法
const handleUpdateTestFileSelect = (file) => {
  migrationTest.update.selectedFile = file.raw
}

const canTestUpdate = () => {
  return migrationTest.update.targetFileId && migrationTest.update.selectedFile
}

const testUpdateOperation = async () => {
  if (!client) {
    ElMessage.error('请先初始化测试')
    return
  }

  // 确认操作
  try {
    await ElMessageBox.confirm(
      '更新测试将删除原文件并上传新文件，此操作不可逆。确定继续吗？',
      '确认Update测试',
      {
        confirmButtonText: '确定',
        cancelButtonText: '取消',
        type: 'warning',
      }
    )
  } catch {
    return
  }

  migrationTest.update.loading = true
  migrationTest.update.result = null

  try {
    const fileId = parseInt(migrationTest.update.targetFileId)
    console.log('开始Update测试:', {
      目标文件ID: fileId,
      新文件名: migrationTest.update.selectedFile.name
    })

    // 步骤1: 获取原文件信息 - 必须成功才能继续
    console.log('步骤1: 获取原文件信息...')
    const originalFileInfo = await client.getFileInfo(fileId)

    if (!originalFileInfo.success || !originalFileInfo.data) {
      throw new Error(`无法获取原文件信息: ${originalFileInfo.message || '文件不存在'}`)
    }

    const originalFileName = originalFileInfo.data.filename || originalFileInfo.data.name || '未知文件'
    const parentFolderId = originalFileInfo.data.parentFileID || originalFileInfo.data.parentID || 0

    console.log('原文件信息:', {
      文件名: originalFileName,
      父目录ID: parentFolderId,
      文件ID: fileId
    })

    // 步骤2: 删除原文件
    console.log('步骤2: 删除原文件...')
    const deleteResult = await client.deleteFile(fileId)
    if (!deleteResult.success) {
      throw new Error(`删除原文件失败: ${deleteResult.message}`)
    }

    console.log('删除结果:', deleteResult)

    // 等待删除完成
    await delay(2000)

    // 步骤2.5: 验证文件是否真的被删除
    console.log('步骤2.5: 验证文件是否被删除...')
    const verifyDeleteInfo = await client.getFileInfo(fileId)
    if (verifyDeleteInfo.success) {
      console.warn('警告: 文件似乎没有被删除，但继续执行更新操作')
    } else {
      console.log('确认: 文件已被删除')
    }

    // 步骤3: 上传新文件到原文件的位置
    console.log('步骤3: 上传新文件...')
    console.log('上传参数:', {
      文件: migrationTest.update.selectedFile.name,
      目标文件名: originalFileName,
      父目录ID: parentFolderId
    })

    const uploadResult = await client.uploadFile(
      migrationTest.update.selectedFile,
      originalFileName,
      { parentFileID: parentFolderId }
    )

    if (!uploadResult.success) {
      throw new Error(`上传新文件失败: ${uploadResult.message}`)
    }

    console.log('上传结果:', uploadResult)

    migrationTest.update.result = {
      success: true,
      timestamp: new Date().toLocaleString(),
      data: {
        originalFile: {
          id: fileId,
          name: originalFileName,
          parentFolderId: parentFolderId,
          deleted: true
        },
        newFile: {
          id: uploadResult.data?.fileID,
          name: originalFileName,
          parentFolderId: parentFolderId,
          uploaded: true
        },
        strategy: '删除+重新上传'
      },
      operation: 'UPDATE'
    }

    ElMessage.success('✅ Update测试通过！文件替换策略可行')

  } catch (error) {
    console.error('Update测试失败:', error)
    migrationTest.update.result = {
      success: false,
      timestamp: new Date().toLocaleString(),
      data: { error: error.message },
      operation: 'UPDATE'
    }
    ElMessage.error(`❌ Update测试失败: ${error.message}`)
  } finally {
    migrationTest.update.loading = false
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
  const tests = ['create', 'read', 'update', 'delete']
  const completedTests = tests.filter(test => migrationTest[test].result)
  const successfulTests = tests.filter(test => migrationTest[test].result?.success)

  if (completedTests.length === 0) return 'info'
  if (successfulTests.length === tests.length) return 'success'
  if (successfulTests.length > 0) return 'warning'
  return 'danger'
}

const getMigrationProgressText = () => {
  const tests = ['create', 'read', 'update', 'delete']
  const completedTests = tests.filter(test => migrationTest[test].result)
  return `${completedTests.length}/4 已测试`
}

const getOverallAssessmentType = () => {
  const tests = ['create', 'read', 'update', 'delete']
  const completedTests = tests.filter(test => migrationTest[test].result)
  const successfulTests = tests.filter(test => migrationTest[test].result?.success)

  if (completedTests.length === 0) return 'info'

  const successRate = (successfulTests.length / completedTests.length) * 100
  if (successRate === 100) return 'success'
  if (successRate >= 75) return 'warning'
  return 'danger'
}

const getOverallAssessmentText = () => {
  const tests = ['create', 'read', 'update', 'delete']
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
  const tests = ['create', 'read', 'update', 'delete']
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

  if (migrationTest.update.result?.success) {
    recommendations.push('✅ 文件更新可通过删除+重新上传实现')
  } else if (migrationTest.update.result) {
    recommendations.push('❌ 文件更新存在问题，替换策略需要优化')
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

.update-card .el-card__header {
  background-color: #fff7e6;
}

.delete-card .el-card__header {
  background-color: #fff1f0;
}
</style>
