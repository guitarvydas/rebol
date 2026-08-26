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
