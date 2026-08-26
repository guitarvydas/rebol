'use strict'

import * as ohm from 'ohm-js';
import * as process from 'process';

const verbose = !!process.env.T2TVERBOSE;

function top (stack) { let v = stack.pop (); stack.push (v); return v; }

function set_top (stack, v) { stack.pop (); stack.push (v); return v; }

let return_value_stack = [];
let rule_name_stack = [];
let depth_prefix = ' ';

function enter_rule (name) {
    if (verbose) {
	pbplog (`${depth_prefix}enter ${name}`);
	depth_prefix += ' ';
    }
    return_value_stack.push ("");
    rule_name_stack.push (name);
}

function set_return (v) {
    set_top (return_value_stack, v);
}

function exit_rule (name) {
    if (verbose) {
	depth_prefix = depth_prefix.substr (1);
	pbplog (`${depth_prefix}exit ${name}`);
    }
    rule_name_stack.pop ();
    return return_value_stack.pop ()
}

const grammar = String.raw`
preduce {
  main = "parse" spaces item spaces pGrammar spaces
  item = string | id
  string = "\"" (~"\"" any)+ "\""
  id = letter idtail*
  idtail = alnum
  pGrammar = "[" grammarItem+ "]"
  grammarItem =
    | space -- space
    | string -- string
    | copyItem -- copy
    | topLevelActionItem -- action
    | ~"[" ~"]" ~"(" ~")" ~"copy" ~space ~string any -- other
  topLevelActionItem = "(" spaces actionItem+ spaces ")"
  copyItem = "copy" spaces id spaces int? spaces id
  actionItem = 
    | "(" spaces actionItem+ spaces ")" -- recparen
    | "[" spaces actionItem+ spaces "]" -- recbrack
    | ~"]" ~"[" ~"(" ~")" ~"copy" any -- other
  int = digit+
}
`;

let args = {};
function resetArgs () {
    args = {};
}
function memoArg (name, accessorString) {
    args [name] = accessorString;
};
function fetchArg (name) {
    return args [name];
}


let parameters = {};
function pushParameter (name, v) {
    if (!parameters [name]) {
        parameters [name] = [];
    }
    parameters [name].push (v);
}
function popParameter (name) {
    parameters [name].pop ();
}
function getParameter (name) {
    let top = parameters [name].pop ();
    parameters [name].push (top);
    return top;
}


let _rewrite = {

main : function (_parse,ws1,item,ws2,pGrammar,ws3,) {
enter_rule ("main");
    set_return (`parse${ws1.rwr ()}${item.rwr ()}${ws2.rwr ()}${pGrammar.rwr ()}${ws3.rwr ()}`);
return exit_rule ("main");
},
item : function (x,) {
enter_rule ("item");
    set_return (`${x.rwr ()}`);
return exit_rule ("item");
},
string : function (lq,cs,rq,) {
enter_rule ("string");
    set_return (`${lq.rwr ()}${cs.rwr ().join ('')}${rq.rwr ()}`);
return exit_rule ("string");
},
id : function (letter,idtail,) {
enter_rule ("id");
    set_return (`${letter.rwr ()}${idtail.rwr ().join ('')}`);
return exit_rule ("id");
},
idtail : function (alnum,) {
enter_rule ("idtail");
    set_return (`${alnum.rwr ()}`);
return exit_rule ("idtail");
},
pGrammar : function (lb,item,rb,) {
enter_rule ("pGrammar");
    set_return (`${lb.rwr ()}${item.rwr ().join ('')}${rb.rwr ()}`);
return exit_rule ("pGrammar");
},
grammarItem_space : function (s,) {
enter_rule ("grammarItem_space");
    set_return (`${s.rwr ()}`);
return exit_rule ("grammarItem_space");
},
grammarItem_string : function (s,) {
enter_rule ("grammarItem_string");
    set_return (`${s.rwr ()}`);
return exit_rule ("grammarItem_string");
},
grammarItem_copy : function (x,) {
enter_rule ("grammarItem_copy");
    set_return (`${x.rwr ()}`);
return exit_rule ("grammarItem_copy");
},
grammarItem_action : function (x,) {
enter_rule ("grammarItem_action");
    set_return (`${x.rwr ()}`);
return exit_rule ("grammarItem_action");
},
grammarItem_other : function (x,) {
enter_rule ("grammarItem_other");
    set_return (`${x.rwr ()}`);
return exit_rule ("grammarItem_other");
},
topLevelActionItem : function (lp,ws1,A,ws2,rp,) {
enter_rule ("topLevelActionItem");
    set_return (``);
return exit_rule ("topLevelActionItem");
},
copyItem : function (_copy,ws1,id,ws2,int,ws3,id2,) {
enter_rule ("copyItem");
    set_return (`${int.rwr ().join ('')}${ws3.rwr ()}${id2.rwr ()}`);
return exit_rule ("copyItem");
},
actionItem_recparen : function (lp,ws1,a,ws2,rp,) {
enter_rule ("actionItem_recparen");
    set_return (``);
return exit_rule ("actionItem_recparen");
},
actionItem_recbrack : function (lb,ws2,a,ws3,rb,) {
enter_rule ("actionItem_recbrack");
    set_return (``);
return exit_rule ("actionItem_recbrack");
},
actionItem_other : function (x,) {
enter_rule ("actionItem_other");
    set_return (``);
return exit_rule ("actionItem_other");
},
int : function (digit,) {
enter_rule ("int");
    set_return (`${digit.rwr ().join ('')}`);
return exit_rule ("int");
},
_terminal: function () { return this.sourceString; },
_iter: function (...children) { return children.map(c => c.rwr ()); }
}
import * as fs from 'fs';

let terminated = false;

function xbreak () {
    terminated = true;
    return '';
}

function xcontinue () {
    terminated = false;
    return '';
}
    
function is_terminated () {
    return terminated;
}
function expand (src, parser) {
    let cst = parser.match (src);
    if (cst.failed ()) {
	//th  row Error (`${cst.message}\ngrammar=${grammarname (grammar)}\nsrc=\n${src}`);
	throw Error (cst.message);
    }
    let sem = parser.createSemantics ();
    sem.addOperation ('rwr', _rewrite);
    return sem (cst).rwr ();
}

function grammarname (s) {
    let n = s.search (/{/);
    return s.substr (0, n).replaceAll (/\n/g,'').trim ();
}

try {
    const argv = process.argv.slice(2);
    let srcFilename = argv[0];
    if ('-' == srcFilename) { srcFilename = 0 }
    let src = fs.readFileSync(srcFilename, 'utf-8');
    try {
	let parser = ohm.grammar (grammar);
	let s = src;
	xcontinue ();
	while (! is_terminated ()) {
	    xbreak ();
	    s = expand (s, parser);
	}
	console.log (s);
	process.exit (0);
    } catch (e) {
	//console.error (`${e}\nargv=${argv}\ngrammar=${grammarname (grammar)}\src=\n${src}`);
	console.error (`${e}\n\ngrammar = "${grammarname (grammar)}\n"`);
	process.exit (1);
    }
} catch (e) {
    console.error (`${e}\n\ngrammar = "${grammarname (grammar)}"\n`);
    process.exit (1);
}

