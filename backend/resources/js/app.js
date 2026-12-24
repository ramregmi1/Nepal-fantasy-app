import Dashboard from './Dashboard.vue'
import {createApp,h} from 'vue'
import {createInertiaApp} from '@inertiajs/vue3'
import Staff from './Staff.vue'

createInertiaApp({
    resolve: name => ({Staff,Dashboard})[name],
    setup({el,App,props,plugin}) {
        createApp({render:()=>h(App,props)}).use(plugin).mount(el)
    },
})
