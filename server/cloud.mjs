import {DatabaseSync} from 'node:sqlite';
import {randomUUID, randomBytes, scryptSync, timingSafeEqual} from 'node:crypto';
import {pathToFileURL} from 'node:url';

const fields = {
  expenses:['description','amount_mad','date','category'],
  budgets:['limit_mad'],
  category_rules:['keyword'],
};
function valid({kind,a,b,time,deleted,data}) {
  if (!Object.hasOwn(fields,kind) || typeof a !== 'string' || !a ||
      typeof b !== 'string' || (kind === 'category_rules' ? !b : b !== '') ||
      !Number.isSafeInteger(time) || time < 1 || time > Date.now()+300000 ||
      typeof deleted !== 'boolean') return false;
  if (deleted) return data === null;
  return data && Object.keys(data).length === fields[kind].length &&
    fields[kind].every(k => k.endsWith('_mad') ? Number.isFinite(data[k]) && data[k]>0 :
      typeof data[k] === 'string' && (k !== 'date' || Number.isFinite(Date.parse(data[k]))));
}

export class Cloud {
  sessions = new Map();
  constructor(path = process.env.CLOUD_DB || new URL('./finfloussi.sqlite',import.meta.url)) {
    this.db = new DatabaseSync(path);
    this.db.exec(`
      CREATE TABLE IF NOT EXISTS accounts(id TEXT PRIMARY KEY,email TEXT UNIQUE,
        salt TEXT,hash BLOB,premium INTEGER DEFAULT 0);
      CREATE TABLE IF NOT EXISTS records(owner TEXT,kind TEXT,a TEXT,b TEXT,time INTEGER,
        value TEXT, PRIMARY KEY(owner,kind,a,b));`);
  }
  provision(email,password,premium=false) {
    if (typeof email !== 'string' || !/^[^\s@]+@[^\s@]+$/.test(email.trim()) || email.length>254 ||
        typeof password !== 'string' || password.length<12 || password.length>256) throw Error('Check email and password (12–256 characters)');
    const salt = randomBytes(16).toString('hex');
    this.db.prepare('INSERT INTO accounts VALUES(?,?,?,?,?)').run(
      randomUUID(),email.trim().toLowerCase(),salt,scryptSync(password,salt,64),Number(premium));
  }
  resetPassword(email,password) {
    if (!password || password.length<12 || password.length>256) throw Error('Expected 12–256 characters');
    const salt=randomBytes(16).toString('hex');
    const result=this.db.prepare('UPDATE accounts SET salt=?,hash=? WHERE email=?')
      .run(salt,scryptSync(password,salt,64),email.trim().toLowerCase());
    if(!result.changes) throw Error('Unknown account');
  }
  simulatePayment(id) {
    const result=this.db.prepare('UPDATE accounts SET premium=1 WHERE id=? AND premium=0').run(id);
    return {id,premium:true,simulated:true,changed:result.changes===1};
  }
  login({email,password}) {
    if(typeof email !== 'string'||typeof password !== 'string'||password.length>256) return null;
    const user = this.db.prepare('SELECT * FROM accounts WHERE email=?').get(email.trim().toLowerCase());
    const hash = scryptSync(password,user?.salt || 'unknown',64);
    if(!user || !timingSafeEqual(hash,user.hash)) return null;
    const token = randomBytes(32).toString('hex');
    for(const [key,s] of this.sessions) if(s.until<=Date.now()) this.sessions.delete(key);
    this.sessions.set(token,{id:user.id,salt:user.salt,until:Date.now()+86400000});
    return {premium:user.premium===1,id:user.id,token,email:user.email};
  }
  authorize(token) {
    const s = this.sessions.get(token);
    if(!s || s.until<=Date.now()) return null;
    return this.db.prepare('SELECT id,email,premium FROM accounts WHERE id=? AND salt=?').get(s.id,s.salt);
  }
  sync(owner,changes) {
    if(!Array.isArray(changes)||!changes.every(valid)) throw Error('Invalid batch');
    const put = this.db.prepare(`INSERT INTO records VALUES(?,?,?,?,?,?)
      ON CONFLICT(owner,kind,a,b) DO UPDATE SET time=excluded.time,value=excluded.value
      WHERE excluded.time>records.time`);
    this.db.exec('BEGIN IMMEDIATE');
    try {
      for(const {kind,a,b,time,deleted,data} of changes) {
        put.run(owner,kind,a,b,time,JSON.stringify({kind,a,b,time,deleted,data}));
      }
      this.db.exec('COMMIT');
    } catch(e) {
      this.db.exec('ROLLBACK');
      throw e;
    }
    return this.db.prepare('SELECT value FROM records WHERE owner=?').all(owner).map(r=>JSON.parse(r.value));
  }
}

if(process.argv[1] && import.meta.url===pathToFileURL(process.argv[1]).href) {
  const cloud = new Cloud();
  const [action,email] = process.argv.slice(2);
  if(action==='create' || action==='create-free') {
    cloud.provision(email,process.env.CLOUD_PASSWORD || '',action==='create');
  } else if(action==='reset-password') {
    cloud.resetPassword(email,process.env.CLOUD_PASSWORD);
  } else if(['enable','disable'].includes(action)) {
    const result = cloud.db.prepare('UPDATE accounts SET premium=? WHERE email=?')
      .run(Number(action==='enable'),email.trim().toLowerCase());
    if(!result.changes) throw Error('Unknown account');
  } else throw Error('Expected create|create-free|reset-password|enable|disable email');
}
