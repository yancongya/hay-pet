const S3rver=require(process.argv[2]);
const fs=require('node:fs');
const path=require('node:path');
const directory=path.resolve(process.argv[3]);
fs.mkdirSync(directory);
const server=new S3rver({address:'127.0.0.1',port:18106,directory,silent:true,allowMismatchedSignatures:false,configureBuckets:[{name:'qa-bucket'}]});
server.run().then(()=>console.log('Ready')).catch(e=>{console.error(e);process.exit(1)});
