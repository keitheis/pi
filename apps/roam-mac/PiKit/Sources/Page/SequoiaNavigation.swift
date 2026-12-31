#if PI_SEQUOIA
	import WebKit

	extension SequoiaWebView {
		static var navigationScript: WKUserScript {
			WKUserScript(source: navigation, injectionTime: .atDocumentStart, forMainFrameOnly: true)
		}

		private static let navigation = """
			(() => {
				if ('navigation' in window || !/^https?:$/.test(location.protocol)) return;
				const navigation = new EventTarget();
				const push = history.pushState.bind(history);
				const replace = history.replaceState.bind(history);
				const marker = '__piRoamEntry';
				const fresh = () => crypto.randomUUID();
				const entries = [];
				let current, pending;

				function stateWithEntryKey(state, key, index) {
					const previousKey = entries[index - 1]?.key;
					return { ...state, [marker]: { key, index, previous: previousKey } };
				}
				function read() {
					let id = history.state?.[marker];
					if (!id || typeof id.key !== 'string' || !Number.isSafeInteger(id.index) ||
						id.index < 0 || id.index > history.length) {
						const state = stateWithEntryKey(history.state, fresh(), current ? current.index + 1 : 0);
						replace(state, '');
						id = state[marker];
					}
					if (id.index > 0 && id.previous && !entries[id.index - 1]) {
						entries[id.index - 1] = { key: id.previous, index: id.index - 1, url: null, sameDocument: false };
					}
					current = { key: id.key, index: id.index, url: location.href, sameDocument: true };
					entries[current.index] = current;
				}
				function emit(type, navigationType, from, info) {
					navigation.dispatchEvent(Object.assign(new Event(type), { navigationType, from, info }));
				}
				function write(method, type, state, title, url) {
					const from = current;
					const adding = type === 'push';
					const index = from.index + Number(adding);
					emit('navigate', type, from);
					method(stateWithEntryKey(state, adding ? fresh() : from.key, index), title, url);
					if (adding) entries.length = index;
					read();
					emit('currententrychange', type, from);
				}
				read();
				history.pushState = (...args) => write(push, 'push', ...args);
				history.replaceState = (...args) => write(replace, 'replace', ...args);
				Object.defineProperty(navigation, 'currentEntry', { get: () => current });
				navigation.entries = () => entries.slice();
				navigation.traverseTo = (key, { info } = {}) => {
					const to = entries.find(entry => entry?.key === key);
					const committed = new Promise((resolve, reject) => {
						if (!to) return reject(new DOMException('Unknown entry', 'InvalidStateError'));
						if (to === current) return resolve(current);
						history.go(to.index - current.index);
						pending = { key, info, resolve, reject };
					});
					return { committed, finished: committed };
				};
				addEventListener('popstate', () => {
					const from = current, move = pending;
					pending = undefined;
					const own = move && move.key === history.state?.[marker]?.key;
					emit('navigate', 'traverse', from, own ? move.info : undefined);
					read();
					emit('currententrychange', 'traverse', from);
					if (own) move.resolve(current);
					else move?.reject(new DOMException('Traversal interrupted', 'AbortError'));
				});
				Object.defineProperty(window, 'navigation', { value: navigation });
			})();
			"""
	}
#endif
