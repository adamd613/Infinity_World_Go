// node --import tsx scripts/realmFixtures.ts && node launch.mjs -- --iw-autotest --iw-realm-test
import { mkdirSync, writeFileSync } from 'node:fs'
import { THEMES } from '../shared/sceneBuilder.js'
import { quickStart } from '../server/ai/campaignHero.js'
import { mulberry32 } from '../shared/dice.js'

Math.random = mulberry32(731)
Date.now = () => 1730000000000
mkdirSync('autotest_screenshots', {recursive:true})
writeFileSync('autotest_screenshots/realms.json', JSON.stringify(THEMES.map(theme => quickStart(theme).scene)))
